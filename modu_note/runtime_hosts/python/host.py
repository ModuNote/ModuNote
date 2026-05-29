#!/usr/bin/env python3
"""JSON-RPC host for ModuNote Python script execution."""

from __future__ import annotations

import contextlib
import io
import json
import os
import sys
import time
import traceback
from typing import Any


def _send(message: dict[str, Any]) -> None:
    sys.stdout.write(json.dumps(message, separators=(",", ":")) + "\n")
    sys.stdout.flush()


def _result(request_id: Any, result: dict[str, Any]) -> None:
    _send({"jsonrpc": "2.0", "id": request_id, "result": result})


def _error(request_id: Any, code: int, message: str) -> None:
    _send({"jsonrpc": "2.0", "id": request_id, "error": {"code": code, "message": message}})


def _notify(method: str, params: dict[str, Any]) -> None:
    _send({"jsonrpc": "2.0", "method": method, "params": params})


def _handle_execute(request_id: Any, params: dict[str, Any]) -> None:
    execution_id = str(params.get("executionId", ""))
    code = str(params.get("code", ""))
    working_directory = str(params.get("workingDirectory", os.getcwd()))
    started = time.monotonic()
    stdout_buffer = io.StringIO()
    stderr_buffer = io.StringIO()
    _notify("runtime.executionStarted", {"executionId": execution_id})
    try:
        os.chdir(working_directory)
        namespace: dict[str, Any] = {"__name__": "__modunote_runtime__"}
        with contextlib.redirect_stdout(stdout_buffer), contextlib.redirect_stderr(stderr_buffer):
            exec(code, namespace, namespace)
        stdout_text = stdout_buffer.getvalue()
        stderr_text = stderr_buffer.getvalue()
        if stdout_text:
            _notify(
                "runtime.output",
                {"executionId": execution_id, "stream": "stdout", "text": stdout_text},
            )
        if stderr_text:
            _notify(
                "runtime.output",
                {"executionId": execution_id, "stream": "stderr", "text": stderr_text},
            )
        duration_ms = int((time.monotonic() - started) * 1000)
        _notify(
            "runtime.executionFinished",
            {"executionId": execution_id, "exitCode": 0, "durationMs": duration_ms},
        )
        _result(
            request_id,
            {
                "executionId": execution_id,
                "exitCode": 0,
                "durationMs": duration_ms,
                "result": "",
            },
        )
    except Exception as error:  # noqa: BLE001 - host reports user-code errors.
        duration_ms = int((time.monotonic() - started) * 1000)
        _notify(
            "runtime.output",
            {
                "executionId": execution_id,
                "stream": "stderr",
                "text": "".join(traceback.format_exception_only(type(error), error)),
            },
        )
        _notify(
            "runtime.executionFinished",
            {"executionId": execution_id, "exitCode": 1, "durationMs": duration_ms},
        )
        _result(
            request_id,
            {
                "executionId": execution_id,
                "exitCode": 1,
                "durationMs": duration_ms,
                "result": "",
            },
        )


def _handle_request(request: dict[str, Any]) -> None:
    method = request.get("method")
    request_id = request.get("id")
    params = request.get("params") or {}
    if method == "runtime.initialize":
        _result(request_id, {"ok": True})
    elif method == "runtime.ping":
        _result(request_id, {"ok": True})
    elif method == "runtime.execute":
        _handle_execute(request_id, params)
    elif method == "runtime.cancel":
        _result(request_id, {"cancelled": True})
    elif method == "runtime.dispose":
        _result(request_id, {"disposed": True})
        raise SystemExit(0)
    else:
        _error(request_id, -32601, f"Unsupported method: {method}")


def main() -> None:
    """Run the JSON-RPC host loop."""
    for line in sys.stdin:
        if not line.strip():
            continue
        try:
            message = json.loads(line)
            if isinstance(message, dict):
                _handle_request(message)
            else:
                _error(None, -32600, "Invalid request")
        except SystemExit:
            raise
        except Exception as error:  # noqa: BLE001 - keep host alive.
            print(f"Host diagnostic: {error}", file=sys.stderr, flush=True)


if __name__ == "__main__":
    main()
