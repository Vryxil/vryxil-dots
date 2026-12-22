"""Conversación con Hyprland por su socket de órdenes."""

from __future__ import annotations

import json
import os
import socket
from pathlib import Path
from typing import Any


class HyprError(RuntimeError):
    pass


def socket_path() -> Path | None:
    signature = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    base = os.environ.get("XDG_RUNTIME_DIR")
    if not signature or not base:
        return None
    path = Path(base) / "hypr" / signature / ".socket.sock"
    return path if path.exists() else None


def available() -> bool:
    return socket_path() is not None


def request(command: str, timeout: float = 4.0) -> str:
    path = socket_path()
    if path is None:
        raise HyprError("Hyprland no está en marcha en esta sesión")
    # Hyprland atiende el socket de forma síncrona: conectar, escribir, leer y cerrar enseguida.
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
            sock.settimeout(timeout)
            sock.connect(str(path))
            sock.sendall(command.encode())
            chunks = []
            while chunk := sock.recv(65536):
                chunks.append(chunk)
    except OSError as error:
        raise HyprError(f"Hyprland no responde: {error}") from error
    return b"".join(chunks).decode(errors="replace")


def query(what: str) -> Any:
    answer = request(f"j/{what}")
    try:
        return json.loads(answer)
    except json.JSONDecodeError as error:
        raise HyprError(answer.strip() or f"respuesta vacía a «{what}»") from error


def run(code: str) -> None:
    """Ejecuta Lua en el compositor (`hyprctl eval`)."""
    answer = request(f"/eval {code}").strip()
    if answer != "ok":
        raise HyprError(answer or "Hyprland no confirmó la orden")


def lua(value: Any) -> str:
    """Serializa un valor de Python como literal de Lua."""
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return repr(value)
    if isinstance(value, str):
        out = value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "\\r").replace("\0", "")
        return f'"{out}"'
    if isinstance(value, (list, tuple)):
        return "{ " + ", ".join(lua(v) for v in value) + " }"
    if isinstance(value, dict):
        return "{ " + ", ".join(f"{k} = {lua(v)}" for k, v in value.items()) + " }"
    raise TypeError(type(value))
