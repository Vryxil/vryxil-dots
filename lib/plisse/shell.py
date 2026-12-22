"""Arranque y órdenes de la interfaz (Quickshell)."""

from __future__ import annotations

import os
import shutil
import subprocess
import time
from pathlib import Path

from . import link, paths

SURFACES = ("gallery", "settings", "clipboard", "launcher", "control", "player", "performance", "notifications", "session")
SECTIONS = ("display", "network", "bluetooth", "sound", "wallpapers", "appearance", "apps", "clipboard", "keys", "about")


def root() -> Path:
    # Se usa la ruta y no el nombre de configuración: si existe ~/.config/quickshell/shell.qml,
    # Quickshell deja de buscar configuraciones con nombre.
    override = os.environ.get("PLISSE_SHELL")
    return Path(override) if override else paths.data() / "shell"


def _qs(*args: str, **kwargs) -> subprocess.CompletedProcess:
    if not shutil.which("quickshell"):
        raise RuntimeError("Quickshell no está instalado")
    return subprocess.run(["quickshell", *args], capture_output=True, text=True, timeout=10, check=False, **kwargs)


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


def start() -> None:
    if not (root() / "shell.qml").exists():
        raise RuntimeError(f"Falta la interfaz en {paths.tilde(root())}")
    link.wake_bluetooth()
    # -n: si ya hay una instancia de esta configuración, sale sin duplicarla.
    done = _qs("-p", str(root()), "-n", "-d")
    if done.returncode:
        raise RuntimeError((done.stderr or done.stdout).strip()[-600:] or "Quickshell no arrancó")


def stop() -> None:
    _qs("kill", "-p", str(root()))
    for _ in range(30):
        if not running():
            return
        time.sleep(0.1)
