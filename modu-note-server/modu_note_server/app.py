"""FastAPI application factory for the ModuNote signaling server."""

from __future__ import annotations

from datetime import UTC, datetime
from typing import Any
from uuid import uuid4

from fastapi import FastAPI, HTTPException, WebSocket, WebSocketDisconnect
from pydantic import ValidationError
from starlette.websockets import WebSocketState

from modu_note_server.models import (
    PEER_TOKEN_PREFIX,
    PROTOCOL_VERSION,
    SIGNALING_SUBPROTOCOL,
    CreateRoomRequest,
    ErrorCode,
    ErrorEnvelope,
    ErrorResponse,
    PeerPresenceEnvelope,
    RegisterClientPeerRequest,
    RelayEnvelope,
    RoomCredentialsResponse,
    RoomSnapshot,
    SignalEnvelope,
)
from modu_note_server.registry import RegistryError, RoomRegistry


ALLOWED_SIGNAL_TYPES: set[str] = {
    "signal.offer",
    "signal.answer",
    "signal.iceCandidate",
}


def create_app(registry: RoomRegistry | None = None) -> FastAPI:
    """Create the FastAPI signaling application."""
    room_registry: RoomRegistry = registry or RoomRegistry()
    app: FastAPI = FastAPI(title="ModuNote Signaling Server")

    @app.get("/health")
    async def health() -> dict[str, str]:
        """Return a lightweight health check."""
        return {"status": "ok"}

    @app.post("/rooms", response_model=RoomCredentialsResponse, status_code=201)
    async def create_room(_: CreateRoomRequest | None = None) -> RoomCredentialsResponse:
        """Create a room and host peer credentials."""
        return await room_registry.create_room()

    @app.get("/rooms", response_model=list[RoomSnapshot])
    async def list_rooms() -> list[RoomSnapshot]:
        """List public collaboration room snapshots."""
        return await room_registry.list_rooms()

    @app.get("/rooms/{room_id}", response_model=RoomSnapshot)
    async def get_room(room_id: str) -> RoomSnapshot:
        """Return one public collaboration room snapshot."""
        try:
            return await room_registry.get_room(room_id)
        except RegistryError as error:
            raise _http_error(error) from error

    @app.post(
        "/rooms/{room_id}/peers",
        response_model=RoomCredentialsResponse,
        status_code=201,
    )
    async def register_client_peer(
        room_id: str,
        _: RegisterClientPeerRequest | None = None,
    ) -> RoomCredentialsResponse:
        """Register the single client peer for a room."""
        try:
            return await room_registry.register_client_peer(room_id)
        except RegistryError as error:
            raise _http_error(error) from error

    @app.websocket("/rooms/{room_id}/ws")
    async def room_websocket(websocket: WebSocket, room_id: str) -> None:
        """Accept a peer-scoped signaling WebSocket and relay SDP/ICE envelopes."""
        peer_id: str | None = websocket.query_params.get("peerId")
        peer_token: str | None = _peer_token_from_subprotocols(
            websocket.headers.get("sec-websocket-protocol", ""),
        )
        if peer_id is None or peer_token is None:
            await websocket.close(code=1008, reason=ErrorCode.INVALID_TOKEN.value)
            return

        try:
            peer_snapshot = await room_registry.connect_peer(
                room_id=room_id,
                peer_id=peer_id,
                peer_token=peer_token,
                websocket=websocket,
            )
        except RegistryError as error:
            await websocket.close(code=1008, reason=error.code.value)
            return

        await websocket.accept(subprotocol=SIGNALING_SUBPROTOCOL)
        await _broadcast_presence(
            registry=room_registry,
            room_id=room_id,
            exclude_peer_id=peer_id,
            envelope=PeerPresenceEnvelope(
                type="peer.joined",
                message_id=_new_message_id("presence"),
                room_id=room_id,
                peer=peer_snapshot,
            ),
        )

        try:
            while True:
                raw_payload: Any = await websocket.receive_json()
                await _handle_signaling_payload(
                    registry=room_registry,
                    websocket=websocket,
                    room_id=room_id,
                    peer_id=peer_id,
                    raw_payload=raw_payload,
                )
        except WebSocketDisconnect:
            pass
        finally:
            left_peer = await room_registry.disconnect_peer(room_id=room_id, peer_id=peer_id)
            if left_peer is not None:
                await _broadcast_presence(
                    registry=room_registry,
                    room_id=room_id,
                    exclude_peer_id=peer_id,
                    envelope=PeerPresenceEnvelope(
                        type="peer.left",
                        message_id=_new_message_id("presence"),
                        room_id=room_id,
                        peer=left_peer,
                    ),
                )

    return app


async def _handle_signaling_payload(
    *,
    registry: RoomRegistry,
    websocket: WebSocket,
    room_id: str,
    peer_id: str,
    raw_payload: Any,
) -> None:
    """Validate and relay one client signaling payload."""
    try:
        envelope: SignalEnvelope = SignalEnvelope.model_validate(raw_payload)
    except ValidationError:
        await _send_error(
            websocket=websocket,
            room_id=room_id,
            code=ErrorCode.INVALID_PAYLOAD,
            message="invalid signaling payload",
        )
        return

    if envelope.protocol_version != PROTOCOL_VERSION:
        await _send_error(
            websocket=websocket,
            room_id=room_id,
            code=ErrorCode.UNSUPPORTED_PROTOCOL_VERSION,
            message="unsupported protocol version",
            message_id=envelope.message_id,
        )
        return
    if envelope.type not in ALLOWED_SIGNAL_TYPES:
        await _send_error(
            websocket=websocket,
            room_id=room_id,
            code=ErrorCode.UNSUPPORTED_MESSAGE_TYPE,
            message="unsupported signaling message type",
            message_id=envelope.message_id,
        )
        return
    if envelope.room_id is not None and envelope.room_id != room_id:
        await _send_error(
            websocket=websocket,
            room_id=room_id,
            code=ErrorCode.INVALID_PAYLOAD,
            message="signaling room mismatch",
            message_id=envelope.message_id,
        )
        return
    if envelope.from_peer_id is not None and envelope.from_peer_id != peer_id:
        await _send_error(
            websocket=websocket,
            room_id=room_id,
            code=ErrorCode.SENDER_MISMATCH,
            message="signaling sender mismatch",
            message_id=envelope.message_id,
        )
        return
    if envelope.to_peer_id is None:
        await _send_error(
            websocket=websocket,
            room_id=room_id,
            code=ErrorCode.INVALID_PAYLOAD,
            message="missing target peer",
            message_id=envelope.message_id,
        )
        return
    if not await registry.peer_exists(room_id=room_id, peer_id=envelope.to_peer_id):
        await _send_error(
            websocket=websocket,
            room_id=room_id,
            code=ErrorCode.PEER_NOT_FOUND,
            message="target peer not found",
            message_id=envelope.message_id,
        )
        return

    try:
        target: WebSocket = await registry.target_websocket(
            room_id=room_id,
            peer_id=envelope.to_peer_id,
        )
    except RegistryError as error:
        await _send_error(
            websocket=websocket,
            room_id=room_id,
            code=error.code,
            message=error.message,
            message_id=envelope.message_id,
        )
        return

    relay: RelayEnvelope = RelayEnvelope(
        type=envelope.type,
        message_id=envelope.message_id,
        room_id=room_id,
        from_peer_id=peer_id,
        to_peer_id=envelope.to_peer_id,
        sent_at=datetime.now(UTC),
        payload=envelope.payload,
    )
    await _safe_send_json(target, relay.model_dump(mode="json", by_alias=True))


async def _broadcast_presence(
    *,
    registry: RoomRegistry,
    room_id: str,
    exclude_peer_id: str,
    envelope: PeerPresenceEnvelope,
) -> None:
    """Broadcast a peer presence envelope to connected room peers."""
    payload: dict[str, Any] = envelope.model_dump(mode="json", by_alias=True)
    websockets: list[WebSocket] = await registry.connected_peer_websockets(
        room_id=room_id,
        exclude_peer_id=exclude_peer_id,
    )
    for websocket in websockets:
        await _safe_send_json(websocket, payload)


async def _send_error(
    *,
    websocket: WebSocket,
    room_id: str | None,
    code: ErrorCode,
    message: str,
    message_id: str | None = None,
) -> None:
    """Send a structured WebSocket error without sensitive token values."""
    envelope: ErrorEnvelope = ErrorEnvelope(
        message_id=message_id or _new_message_id("error"),
        room_id=room_id,
        code=code,
        message=message,
    )
    await _safe_send_json(websocket, envelope.model_dump(mode="json", by_alias=True))


async def _safe_send_json(websocket: WebSocket, payload: dict[str, Any]) -> None:
    """Send JSON only while the WebSocket is connected."""
    if websocket.application_state == WebSocketState.CONNECTED:
        await websocket.send_json(payload)


def _peer_token_from_subprotocols(header_value: str) -> str | None:
    """Extract the peer token from WebSocket subprotocol header values."""
    protocols: list[str] = [
        value.strip()
        for value in header_value.split(",")
        if value.strip()
    ]
    if SIGNALING_SUBPROTOCOL not in protocols:
        return None
    for protocol in protocols:
        if protocol.startswith(PEER_TOKEN_PREFIX):
            token: str = protocol.removeprefix(PEER_TOKEN_PREFIX)
            return token or None
    return None


def _http_error(error: RegistryError) -> HTTPException:
    """Convert a registry error to an HTTP exception."""
    status_code: int = _status_code_for_error(error.code)
    response: ErrorResponse = ErrorResponse(code=error.code, message=error.message)
    return HTTPException(
        status_code=status_code,
        detail=response.model_dump(mode="json"),
    )


def _status_code_for_error(code: ErrorCode) -> int:
    """Map a stable error code to an HTTP status code."""
    match code:
        case ErrorCode.ROOM_NOT_FOUND | ErrorCode.PEER_NOT_FOUND:
            return 404
        case ErrorCode.ROOM_FULL | ErrorCode.DUPLICATE_CONNECTION:
            return 409
        case ErrorCode.INVALID_TOKEN:
            return 403
        case _:
            return 400


def _new_message_id(prefix: str) -> str:
    """Generate a server-owned message identifier."""
    return f"{prefix}_{uuid4().hex}"
