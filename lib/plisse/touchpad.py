"""Desplazamiento del touchpad: con dos dedos o por el borde, y en qué sentido."""

from __future__ import annotations

import re
from pathlib import Path
from typing import Any

from . import hypr, paths, settings

# libinput admite un método o el otro, nunca los dos. Lo que un dispositivo no sabe hacer, un ratón por ejemplo, no lo cambia.
METHODS = {"fingers": "2fg", "edge": "edge"}
OPTIONS = {"scroll": "scroll_method", "natural": "natural_scroll"}      # cómo lo llama Hyprland


def present() -> bool:
    """¿Hay algún touchpad? Se reconoce como lo hace udev: mueve el puntero y nota dedos, pero no un lápiz."""
    for device in Path("/sys/class/input").glob("input*"):
        try:
            pointer = int((device / "properties").read_text().split()[-1], 16) & 1
            keys = [int(word, 16) for word in (device / "capabilities/key").read_text().split()][::-1]
        except (OSError, ValueError, IndexError):
            continue
        tools = keys[5] if len(keys) > 5 else 0         # BTN_TOOL_PEN = 320, BTN_TOOL_FINGER = 325
        if pointer and tools >> 5 & 1 and not tools & 1:
            return True
    return False


def pinned() -> list[str]:
    """Lo que fija user.lua, que se carga al final y siempre manda."""
    try:
        text = (paths.config_home() / "hypr" / "user.lua").read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return []
    text = re.sub(r"--.*", "", text)
    # El `natural_scroll` de fuera de `touchpad` es el del ratón.
    pad = " ".join(re.findall(r"touchpad\s*=\s*\{([^{}]*)", text))
    return [name for name, option in OPTIONS.items() if re.search(rf"\b{option}\b", pad if name == "natural" else text)]


def code(cfg: dict[str, Any], skip: list[str] | None = None) -> str:
    conf: dict[str, Any] = {}
    if "scroll" not in (skip or []):
        conf["scroll_method"] = METHODS[cfg["scroll"]]
    if "natural" not in (skip or []):
        conf["touchpad"] = {"natural_scroll": cfg["natural"]}
    return f"hl.config({hypr.lua({'input': conf})})\n" if conf else ""


def apply() -> None:
    """Guarda lo elegido para el próximo arranque y lo pone en marcha ya."""
    cfg = settings.get("touchpad")
    paths.write(paths.config_home() / "hypr" / "plisse" / "generated" / "touchpad.lua",
                "-- Generado por Plissé desde Ajustes › Atajos y touchpad. user.lua se carga después y manda.\n" + code(cfg))
    live = code(cfg, pinned())
    if live and hypr.available():
        hypr.run(live)


def status() -> dict[str, Any]:
    return {**settings.get("touchpad"), "present": present(), "pinned": pinned()}


def choose(name: str, value: Any) -> None:
    if name in pinned():
        raise RuntimeError(f"Lo fija tu ~/.config/hypr/user.lua, con «{OPTIONS[name]}». Quítalo de ahí para elegirlo aquí.")
    settings.put(f"touchpad.{name}", value)
    apply()
