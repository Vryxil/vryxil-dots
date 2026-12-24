"""Arranque y órdenes de la interfaz (Quickshell)."""

from __future__ import annotations

import os
import subprocess
import time
from pathlib import Path

from . import paths


def root() -> Path:
    # Se usa la ruta y no el nombre de configuración: si existe ~/.config/quickshell/shell.qml,
    # Quickshell deja de buscar configuraciones con nombre.
    override = os.environ.get("PLISSE_SHELL")
    return Path(override) if override else paths.data() / "shell"


def _qs(*args: str, **kwargs) -> subprocess.CompletedProcess:
    try:
        return subprocess.run(["quickshell", *args], capture_output=True, text=True, timeout=10, check=False, **kwargs)
    except FileNotFoundError:
        raise RuntimeError("Quickshell no está instalado") from None


def running() -> bool:
    try:
        return "Instance" in _qs("list", "-p", str(root())).stdout
    except (RuntimeError, subprocess.TimeoutExpired):
        return False


def call(target: str, function: str, *args: str) -> str:
    # Con un idioma sin UTF-8, Qt mete un aviso en la salida, delante de la respuesta.
    done = _qs("ipc", "-p", str(root()), "call", target, function, *args, env={**os.environ, "LC_ALL": "C.UTF-8"})
    if done.returncode:
        raise RuntimeError("La interfaz no está en marcha (plisse shell start)")
    return done.stdout.strip()


def tell(target: str, function: str, *args: str) -> None:
    """Como `call`, pero sin esperar respuesta. El `sh` intermedio lo suelta: no deja un proceso terminado a cargo de quien llama."""
    try:
        subprocess.run(["sh", "-c", '"$@" & exit 0', "sh", "quickshell", "ipc", "-p", str(root()), "call", target, function, *args],
                       stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    except OSError:
        pass


def start() -> None:
    if not (root() / "shell.qml").exists():
        raise RuntimeError(f"Falta la interfaz en {paths.tilde(root())}")
    from . import link

    link.wake_bluetooth()
    # -n: si ya hay una instancia de esta configuración, sale sin duplicarla.
    # Sin el registro de depuración: apunta en memoria cada suceso del escritorio, y un título que cambie sin parar
    # (una terminal con un girador) son cientos de megas al día. Los avisos y errores se guardan igual.
    order, brief = ("-p", str(root()), "-n", "-d"), "--no-detailed-logs"
    done = _qs(*order, brief)
    if done.returncode and brief in done.stderr + done.stdout:
        done = _qs(*order)              # esta versión de Quickshell no la conoce
    if done.returncode:
        raise RuntimeError((done.stderr or done.stdout).strip()[-600:] or "Quickshell no arrancó")


def stop() -> None:
    _qs("kill", "-p", str(root()))
    for _ in range(30):
        if not running():
            return
        time.sleep(0.1)
