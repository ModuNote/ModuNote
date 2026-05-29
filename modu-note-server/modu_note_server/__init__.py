"""FastAPI signaling server package for ModuNote collaboration."""

from modu_note_server.app import create_app

__all__: list[str] = ["create_app"]
