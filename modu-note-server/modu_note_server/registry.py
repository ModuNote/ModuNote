"""In-memory room registry used by the signaling API."""

from __future__ import annotations

import asyncio
import hmac
import secrets
from dataclasses import dataclass, field
from datetime import UTC, datetime, timedelta

from fastapi import WebSocket

from modu_note_server.models import (
    ErrorCode,
    PeerCredentials,
    PeerRole,
    PeerSnapshot,
    RoomCredentialsResponse,
    RoomSnapshot,
    RoomStatus,
)


class RegistryError(Exception):
    """Base class for structured room registry failures."""

    def __init__(self, code: ErrorCode, message: str) -> None:
        """Create a registry error with a stable public error code."""
        super().__init__(message)
        self.code: ErrorCode = code
        self.message: str = message


@dataclass(slots=True)
class PeerRecord:
    """Internal peer registry record containing secret connection material."""

    peer_id: str
    role: PeerRole
    peer_token: str
    connected: bool = False
    websocket: WebSocket | None = None


@dataclass(slots=True)
class RoomRecord:
    """Internal room registry record."""

    room_id: str
    created_at: datetime
    updated_at: datetime
    host_peer_id: str
    client_peer_id: str | None = None
    peers: dict[str, PeerRecord] = field(default_factory=dict)


class RoomRegistry:
    """Concurrency-safe in-memory registry for collaboration rooms."""

    def __init__(self, room_ttl: timedelta = timedelta(hours=24)) -> None:
        """Create an empty room registry."""
        self._rooms: dict[str, RoomRecord] = {}
        self._lock: asyncio.Lock = asyncio.Lock()
        self._room_ttl: timedelta = room_ttl

    async def create_room(self) -> RoomCredentialsResponse:
        """Create a room and its host peer credentials."""
        async with self._lock:
            self._cleanup_stale_rooms_locked()
            now: datetime = datetime.now(UTC)
            room_id: str = self._new_identifier("room")
            host_peer: PeerRecord = PeerRecord(
                peer_id=self._new_identifier("peer"),
                role=PeerRole.HOST,
                peer_token=self._new_token(),
            )
            room: RoomRecord = RoomRecord(
                room_id=room_id,
                created_at=now,
                updated_at=now,
                host_peer_id=host_peer.peer_id,
                peers={host_peer.peer_id: host_peer},
            )
            self._rooms[room_id] = room
            return RoomCredentialsResponse(
                room=self._snapshot(room),
                peer=self._credentials(host_peer),
            )

    async def register_client_peer(self, room_id: str) -> RoomCredentialsResponse:
        """Register the single client peer for an existing room."""
        async with self._lock:
            self._cleanup_stale_rooms_locked()
            room: RoomRecord = self._require_room(room_id)
            if room.client_peer_id is not None:
                raise RegistryError(ErrorCode.ROOM_FULL, "room already has a client peer")
            now: datetime = datetime.now(UTC)
            client_peer: PeerRecord = PeerRecord(
                peer_id=self._new_identifier("peer"),
                role=PeerRole.CLIENT,
                peer_token=self._new_token(),
            )
            room.client_peer_id = client_peer.peer_id
            room.peers[client_peer.peer_id] = client_peer
            room.updated_at = now
            return RoomCredentialsResponse(
                room=self._snapshot(room),
                peer=self._credentials(client_peer),
            )

    async def list_rooms(self) -> list[RoomSnapshot]:
        """Return public snapshots for all rooms."""
        async with self._lock:
            self._cleanup_stale_rooms_locked()
            return [self._snapshot(room) for room in self._rooms.values()]

    async def get_room(self, room_id: str) -> RoomSnapshot:
        """Return one public room snapshot."""
        async with self._lock:
            self._cleanup_stale_rooms_locked()
            return self._snapshot(self._require_room(room_id))

    async def connect_peer(
        self,
        *,
        room_id: str,
        peer_id: str,
        peer_token: str,
        websocket: WebSocket,
    ) -> PeerSnapshot:
        """Bind a validated WebSocket to one registered peer."""
        async with self._lock:
            self._cleanup_stale_rooms_locked()
            room: RoomRecord = self._require_room(room_id)
            peer: PeerRecord = self._require_peer(room, peer_id)
            if not hmac.compare_digest(peer.peer_token, peer_token):
                raise RegistryError(ErrorCode.INVALID_TOKEN, "invalid peer token")
            if peer.connected:
                raise RegistryError(
                    ErrorCode.DUPLICATE_CONNECTION,
                    "peer already has an active connection",
                )
            peer.connected = True
            peer.websocket = websocket
            room.updated_at = datetime.now(UTC)
            return self._peer_snapshot(peer)

    async def disconnect_peer(self, *, room_id: str, peer_id: str) -> PeerSnapshot | None:
        """Clear the active WebSocket for a peer if it is connected."""
        async with self._lock:
            room: RoomRecord | None = self._rooms.get(room_id)
            if room is None:
                return None
            peer: PeerRecord | None = room.peers.get(peer_id)
            if peer is None or not peer.connected:
                return None
            peer.connected = False
            peer.websocket = None
            room.updated_at = datetime.now(UTC)
            return self._peer_snapshot(peer)

    async def connected_peer_websockets(
        self,
        *,
        room_id: str,
        exclude_peer_id: str | None = None,
    ) -> list[WebSocket]:
        """Return connected WebSockets in a room, optionally excluding one peer."""
        async with self._lock:
            room: RoomRecord = self._require_room(room_id)
            websockets: list[WebSocket] = []
            for peer in room.peers.values():
                if peer.peer_id == exclude_peer_id or not peer.connected:
                    continue
                if peer.websocket is not None:
                    websockets.append(peer.websocket)
            return websockets

    async def target_websocket(self, *, room_id: str, peer_id: str) -> WebSocket:
        """Return the active WebSocket for a target peer in the same room."""
        async with self._lock:
            room: RoomRecord = self._require_room(room_id)
            peer: PeerRecord = self._require_peer(room, peer_id)
            if not peer.connected or peer.websocket is None:
                raise RegistryError(ErrorCode.TARGET_UNAVAILABLE, "target peer is not connected")
            return peer.websocket

    async def peer_exists(self, *, room_id: str, peer_id: str) -> bool:
        """Return whether a peer belongs to a room."""
        async with self._lock:
            room: RoomRecord = self._require_room(room_id)
            return peer_id in room.peers

    def _require_room(self, room_id: str) -> RoomRecord:
        """Return a room or raise a structured not-found error."""
        room: RoomRecord | None = self._rooms.get(room_id)
        if room is None:
            raise RegistryError(ErrorCode.ROOM_NOT_FOUND, "room not found")
        return room

    def _require_peer(self, room: RoomRecord, peer_id: str) -> PeerRecord:
        """Return a peer in a room or raise a structured not-found error."""
        peer: PeerRecord | None = room.peers.get(peer_id)
        if peer is None:
            raise RegistryError(ErrorCode.PEER_NOT_FOUND, "peer not found")
        return peer

    def _snapshot(self, room: RoomRecord) -> RoomSnapshot:
        """Convert an internal room record to a public snapshot."""
        return RoomSnapshot(
            room_id=room.room_id,
            status=self._status(room),
            host_peer_id=room.host_peer_id,
            client_peer_id=room.client_peer_id,
            peers=[self._peer_snapshot(peer) for peer in room.peers.values()],
            created_at=room.created_at,
            updated_at=room.updated_at,
        )

    def _peer_snapshot(self, peer: PeerRecord) -> PeerSnapshot:
        """Convert an internal peer record to a public snapshot."""
        return PeerSnapshot(
            peer_id=peer.peer_id,
            role=peer.role,
            connected=peer.connected,
        )

    def _credentials(self, peer: PeerRecord) -> PeerCredentials:
        """Convert an internal peer record to private credentials."""
        return PeerCredentials(
            peer_id=peer.peer_id,
            role=peer.role,
            peer_token=peer.peer_token,
        )

    def _status(self, room: RoomRecord) -> RoomStatus:
        """Return the public lifecycle status for a room."""
        if room.client_peer_id is None:
            return RoomStatus.WAITING_FOR_CLIENT
        return RoomStatus.READY

    def _cleanup_stale_rooms_locked(self) -> None:
        """Remove inactive rooms that exceeded the registry TTL."""
        now: datetime = datetime.now(UTC)
        stale_room_ids: list[str] = []
        for room_id, room in self._rooms.items():
            if any(peer.connected for peer in room.peers.values()):
                continue
            if now - room.updated_at > self._room_ttl:
                stale_room_ids.append(room_id)
        for room_id in stale_room_ids:
            del self._rooms[room_id]

    def _new_identifier(self, prefix: str) -> str:
        """Generate a non-sequential public identifier."""
        return f"{prefix}_{secrets.token_urlsafe(12)}"

    def _new_token(self) -> str:
        """Generate an opaque token safe for WebSocket subprotocol values."""
        return secrets.token_urlsafe(32)
