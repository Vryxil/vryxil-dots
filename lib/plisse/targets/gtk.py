"""Preferencia claro/oscuro para GTK, navegadores y portales (org.freedesktop.appearance)."""

from __future__ import annotations

import shutil
import subprocess
from typing import Any

from .. import paths

SCHEMA = ["org.gnome.desktop.interface", "color-scheme"]


def _gsettings(*args: str) -> str:
    done = subprocess.run(["gsettings", *args], capture_output=True, text=True, timeout=4, check=False)
    if done.returncode:
        raise RuntimeError(done.stderr.strip().splitlines()[0] if done.stderr.strip() else "gsettings falló")
    return done.stdout.strip()


def _memory():
    return paths.state() / "gtk-before"


def apply(theme: dict[str, Any], cfg: dict[str, Any]) -> str:
    if not cfg["appearance"]["syncApps"]:
        return "desactivado en Ajustes"
    if not shutil.which("gsettings"):
        return "omitido: gsettings no está instalado"
    if not _memory().exists():
        paths.write(_memory(), _gsettings("get", *SCHEMA))
    _gsettings("set", *SCHEMA, "prefer-dark" if theme["mode"] == "dark" else "prefer-light")
    return "modo claro/oscuro comunicado"


def detach() -> None:
    if _memory().exists() and shutil.which("gsettings"):
        _gsettings("set", *SCHEMA, _memory().read_text(encoding="utf-8").strip())
    _memory().unlink(missing_ok=True)
