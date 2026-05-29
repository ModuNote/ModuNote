"""Development entry point for the ModuNote signaling server."""

import uvicorn

from modu_note_server.app import create_app


app = create_app()


def main() -> None:
    """Run the signaling server with uvicorn for local development."""
    uvicorn.run("main:app", host="127.0.0.1", port=8000, reload=True)


if __name__ == "__main__":
    main()
