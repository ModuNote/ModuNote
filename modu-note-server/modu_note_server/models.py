"""Typed REST and WebSocket protocol models for ModuNote signaling."""

from __future__ import annotations

from datetime import UTC, datetime
from enum import StrEnum
from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, Field


PROTOCOL_VERSION: int = 1
SIGNALING_SUBPROTOCOL: str = "modu-note.v1"
PEER_TOKEN_PREFIX: str = "peer-token."


class PeerRole(StrEnum):
    """Role assigned to a peer in a two-party collaboration room."""

    HOST = "host"
    CLIENT = "client"


class RoomStatus(StrEnum):
    """Lifecycle status exposed in room snapshots."""

    WAITING_FOR_CLIENT = "waitingForClient"
    READY = "ready"


class ErrorCode(StrEnum):
    """Stable structured error codes returned by REST and signaling handlers."""

    ROOM_NOT_FOUND = "roomNotFound"
    ROOM_FULL = "roomFull"
    PEER_NOT_FOUND = "peerNotFound"
    INVALID_TOKEN = "invalidToken"
    DUPLICATE_CONNECTION = "duplicateConnection"
    INVALID_PAYLOAD = "invalidPayload"
    UNSUPPORTED_PROTOCOL_VERSION = "unsupportedProtocolVersion"
    SENDER_MISMATCH = "senderMismatch"
    UNSUPPORTED_MESSAGE_TYPE = "unsupportedMessageType"
    TARGET_UNAVAILABLE = "targetUnavailable"


class ErrorResponse(BaseModel):
    """Structured error response that never contains raw peer tokens."""

    code: ErrorCode
    message: str


class PeerSnapshot(BaseModel):
    """Public peer metadata safe to expose in room snapshots."""

    peer_id: str = Field(alias="peerId")
    role: PeerRole
    connected: bool = False

    model_config = ConfigDict(populate_by_name=True)


class RoomSnapshot(BaseModel):
    """Public room state returned from REST endpoints."""

    room_id: str = Field(alias="roomId")
    status: RoomStatus
    host_peer_id: str = Field(alias="hostPeerId")
    client_peer_id: str | None = Field(default=None, alias="clientPeerId")
    peers: list[PeerSnapshot]
    created_at: datetime = Field(alias="createdAt")
    updated_at: datetime = Field(alias="updatedAt")

    model_config = ConfigDict(populate_by_name=True)


class PeerCredentials(BaseModel):
    """Room-scoped credentials returned when a peer is registered."""

    peer_id: str = Field(alias="peerId")
    role: PeerRole
    peer_token: str = Field(alias="peerToken")

    model_config = ConfigDict(populate_by_name=True)


class RoomCredentialsResponse(BaseModel):
    """Response returned when a room or client peer is created."""

    room: RoomSnapshot
    peer: PeerCredentials


class CreateRoomRequest(BaseModel):
    """Request payload for creating a collaboration room."""

    title: str | None = None


class RegisterClientPeerRequest(BaseModel):
    """Request payload for registering the single client peer."""

    display_name: str | None = Field(default=None, alias="displayName")

    model_config = ConfigDict(populate_by_name=True)


class SignalEnvelope(BaseModel):
    """Versioned signaling message exchanged over a room WebSocket."""

    protocol_version: int = Field(alias="protocolVersion")
    type: str
    message_id: str = Field(alias="messageId")
    to_peer_id: str | None = Field(default=None, alias="toPeerId")
    payload: dict[str, Any] = Field(default_factory=dict)
    room_id: str | None = Field(default=None, alias="roomId")
    from_peer_id: str | None = Field(default=None, alias="fromPeerId")
    sent_at: datetime | None = Field(default=None, alias="sentAt")

    model_config = ConfigDict(extra="forbid", populate_by_name=True)


class RelayEnvelope(BaseModel):
    """Server-stamped signaling message forwarded to the addressed peer."""

    protocol_version: Literal[1] = Field(default=1, alias="protocolVersion")
    type: str
    message_id: str = Field(alias="messageId")
    room_id: str = Field(alias="roomId")
    from_peer_id: str = Field(alias="fromPeerId")
    to_peer_id: str = Field(alias="toPeerId")
    sent_at: datetime = Field(alias="sentAt")
    payload: dict[str, Any] = Field(default_factory=dict)

    model_config = ConfigDict(populate_by_name=True)


class PeerPresenceEnvelope(BaseModel):
    """Server-owned peer presence message."""

    protocol_version: Literal[1] = Field(default=1, alias="protocolVersion")
    type: Literal["peer.joined", "peer.left"]
    message_id: str = Field(alias="messageId")
    room_id: str = Field(alias="roomId")
    peer: PeerSnapshot
    sent_at: datetime = Field(default_factory=lambda: datetime.now(UTC), alias="sentAt")

    model_config = ConfigDict(populate_by_name=True)


class ErrorEnvelope(BaseModel):
    """Structured WebSocket error message that redacts sensitive values."""

    protocol_version: Literal[1] = Field(default=1, alias="protocolVersion")
    type: Literal["error"] = "error"
    message_id: str = Field(alias="messageId")
    room_id: str | None = Field(default=None, alias="roomId")
    code: ErrorCode
    message: str
    sent_at: datetime = Field(default_factory=lambda: datetime.now(UTC), alias="sentAt")

    model_config = ConfigDict(populate_by_name=True)
