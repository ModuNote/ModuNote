"""Tests for the ModuNote FastAPI signaling server."""

from __future__ import annotations

from collections.abc import Generator
from datetime import timedelta
from typing import Any

import pytest
from fastapi.testclient import TestClient
from starlette.websockets import WebSocketDisconnect

from modu_note_server.app import create_app
from modu_note_server.models import PEER_TOKEN_PREFIX, SIGNALING_SUBPROTOCOL
from modu_note_server.registry import RoomRegistry


@pytest.fixture()
def client() -> Generator[TestClient]:
    """Create an isolated FastAPI test client."""
    with TestClient(create_app()) as test_client:
        yield test_client


def test_room_creation_returns_host_credentials(client: TestClient) -> None:
    """Room creation also registers the host peer and token."""
    response = client.post("/rooms", json={})

    assert response.status_code == 201
    payload: dict[str, Any] = response.json()
    room: dict[str, Any] = payload["room"]
    peer: dict[str, Any] = payload["peer"]

    assert room["roomId"].startswith("room_")
    assert room["hostPeerId"] == peer["peerId"]
    assert room["clientPeerId"] is None
    assert room["status"] == "waitingForClient"
    assert peer["role"] == "host"
    assert peer["peerToken"]
    assert "peerToken" not in room


def test_client_registration_returns_client_credentials(client: TestClient) -> None:
    """The single client peer receives credentials and updates room readiness."""
    room_response = client.post("/rooms", json={}).json()
    room_id: str = room_response["room"]["roomId"]

    response = client.post(f"/rooms/{room_id}/peers", json={})

    assert response.status_code == 201
    payload: dict[str, Any] = response.json()
    room: dict[str, Any] = payload["room"]
    peer: dict[str, Any] = payload["peer"]

    assert room["roomId"] == room_id
    assert room["clientPeerId"] == peer["peerId"]
    assert room["status"] == "ready"
    assert peer["role"] == "client"
    assert peer["peerToken"]
    assert "peerToken" not in room


def test_third_peer_registration_is_rejected(client: TestClient) -> None:
    """A room can contain only one host and one client in the MVP."""
    room_response = client.post("/rooms", json={}).json()
    room_id: str = room_response["room"]["roomId"]
    client.post(f"/rooms/{room_id}/peers", json={})

    response = client.post(f"/rooms/{room_id}/peers", json={})

    assert response.status_code == 409
    assert response.json()["detail"]["code"] == "roomFull"


def test_websocket_rejects_missing_token_subprotocol(client: TestClient) -> None:
    """A peer token must be supplied via WebSocket subprotocols."""
    host = _create_host(client)

    with pytest.raises(WebSocketDisconnect) as error:
        with client.websocket_connect(
            f"/rooms/{host['roomId']}/ws?peerId={host['peerId']}",
            subprotocols=[SIGNALING_SUBPROTOCOL],
        ):
            pass

    assert error.value.code == 1008


def test_websocket_rejects_invalid_token_subprotocol(client: TestClient) -> None:
    """A mismatched peer token must not establish room presence."""
    host = _create_host(client)

    with pytest.raises(WebSocketDisconnect) as error:
        with client.websocket_connect(
            f"/rooms/{host['roomId']}/ws?peerId={host['peerId']}",
            subprotocols=[
                SIGNALING_SUBPROTOCOL,
                f"{PEER_TOKEN_PREFIX}not-the-token",
            ],
        ):
            pass

    assert error.value.code == 1008


def test_websocket_rejects_duplicate_peer_connection(client: TestClient) -> None:
    """Only one active WebSocket can own a peer identity."""
    host = _create_host(client)

    with _connect_peer(client, host) as host_ws:
        assert host_ws.accepted_subprotocol == SIGNALING_SUBPROTOCOL
        with pytest.raises(WebSocketDisconnect) as error:
            with _connect_peer(client, host):
                pass

    assert error.value.code == 1008


def test_client_join_notifies_host(client: TestClient) -> None:
    """Connecting the client broadcasts a peer.joined event to the host."""
    host = _create_host(client)
    client_peer = _register_client(client, host["roomId"])

    with _connect_peer(client, host) as host_ws:
        with _connect_peer(client, client_peer):
            joined: dict[str, Any] = host_ws.receive_json()

    assert joined["protocolVersion"] == 1
    assert joined["type"] == "peer.joined"
    assert joined["roomId"] == host["roomId"]
    assert joined["peer"]["peerId"] == client_peer["peerId"]
    assert "peerToken" not in joined


def test_offer_is_relayed_with_server_stamped_sender(client: TestClient) -> None:
    """The server relays SDP offers with server-derived sender metadata."""
    host = _create_host(client)
    client_peer = _register_client(client, host["roomId"])

    with _connect_peer(client, host) as host_ws:
        with _connect_peer(client, client_peer) as client_ws:
            host_ws.receive_json()
            host_ws.send_json(
                {
                    "protocolVersion": 1,
                    "type": "signal.offer",
                    "messageId": "msg-offer-1",
                    "toPeerId": client_peer["peerId"],
                    "payload": {"sdp": "offer-sdp", "sdpType": "offer"},
                }
            )
            relay: dict[str, Any] = client_ws.receive_json()

    assert relay["protocolVersion"] == 1
    assert relay["type"] == "signal.offer"
    assert relay["messageId"] == "msg-offer-1"
    assert relay["roomId"] == host["roomId"]
    assert relay["fromPeerId"] == host["peerId"]
    assert relay["toPeerId"] == client_peer["peerId"]
    assert relay["sentAt"]
    assert relay["payload"] == {"sdp": "offer-sdp", "sdpType": "offer"}


def test_spoofed_sender_is_rejected(client: TestClient) -> None:
    """A client cannot override the connection-derived sender identity."""
    host = _create_host(client)
    client_peer = _register_client(client, host["roomId"])

    with _connect_peer(client, host) as host_ws:
        host_ws.send_json(
            {
                "protocolVersion": 1,
                "type": "signal.offer",
                "messageId": "msg-spoof",
                "fromPeerId": client_peer["peerId"],
                "toPeerId": client_peer["peerId"],
                "payload": {},
            }
        )
        error: dict[str, Any] = host_ws.receive_json()

    assert error["type"] == "error"
    assert error["code"] == "senderMismatch"
    assert "peerToken" not in str(error)


def test_missing_protocol_version_is_rejected(client: TestClient) -> None:
    """Every signaling envelope must include the supported protocol version."""
    host = _create_host(client)
    client_peer = _register_client(client, host["roomId"])

    with _connect_peer(client, host) as host_ws:
        host_ws.send_json(
            {
                "type": "signal.offer",
                "messageId": "msg-no-version",
                "toPeerId": client_peer["peerId"],
                "payload": {},
            }
        )
        error: dict[str, Any] = host_ws.receive_json()

    assert error["type"] == "error"
    assert error["code"] == "invalidPayload"


def test_unsupported_protocol_version_is_rejected(client: TestClient) -> None:
    """Unsupported protocol versions are rejected before relay."""
    host = _create_host(client)
    client_peer = _register_client(client, host["roomId"])

    with _connect_peer(client, host) as host_ws:
        host_ws.send_json(
            {
                "protocolVersion": 999,
                "type": "signal.offer",
                "messageId": "msg-bad-version",
                "toPeerId": client_peer["peerId"],
                "payload": {},
            }
        )
        error: dict[str, Any] = host_ws.receive_json()

    assert error["type"] == "error"
    assert error["code"] == "unsupportedProtocolVersion"


def test_editor_payload_relay_is_rejected(client: TestClient) -> None:
    """The signaling server rejects editor preview or command messages."""
    host = _create_host(client)
    client_peer = _register_client(client, host["roomId"])

    with _connect_peer(client, host) as host_ws:
        host_ws.send_json(
            {
                "protocolVersion": 1,
                "type": "preview.pen.sample",
                "messageId": "msg-preview",
                "toPeerId": client_peer["peerId"],
                "payload": {},
            }
        )
        error: dict[str, Any] = host_ws.receive_json()

    assert error["type"] == "error"
    assert error["code"] == "unsupportedMessageType"


def test_stale_inactive_rooms_are_cleaned_up() -> None:
    """Inactive rooms are removed after the configured registry TTL."""
    registry = RoomRegistry(room_ttl=timedelta(seconds=0))
    with TestClient(create_app(registry)) as client:
        client.post("/rooms", json={})
        response = client.get("/rooms")

    assert response.status_code == 200
    assert response.json() == []


def _create_host(client: TestClient) -> dict[str, str]:
    """Create one room and return flattened host credentials."""
    payload: dict[str, Any] = client.post("/rooms", json={}).json()
    return {
        "roomId": payload["room"]["roomId"],
        "peerId": payload["peer"]["peerId"],
        "peerToken": payload["peer"]["peerToken"],
    }


def _register_client(client: TestClient, room_id: str) -> dict[str, str]:
    """Register a client peer and return flattened credentials."""
    payload: dict[str, Any] = client.post(f"/rooms/{room_id}/peers", json={}).json()
    return {
        "roomId": payload["room"]["roomId"],
        "peerId": payload["peer"]["peerId"],
        "peerToken": payload["peer"]["peerToken"],
    }


def _connect_peer(client: TestClient, credentials: dict[str, str]) -> Any:
    """Open a room WebSocket using peer-token subprotocol credentials."""
    return client.websocket_connect(
        f"/rooms/{credentials['roomId']}/ws?peerId={credentials['peerId']}",
        subprotocols=[
            SIGNALING_SUBPROTOCOL,
            f"{PEER_TOKEN_PREFIX}{credentials['peerToken']}",
        ],
    )
