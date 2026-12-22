"""Bordes, sombras y carácter del movimiento en Hyprland."""

from __future__ import annotations

from typing import Any

from .. import hypr, paths


def folder():
    return paths.config_home() / "hypr" / "plisse" / "generated"


def _rgba(value: str, alpha: str = "ff") -> str:
    return f"rgba({value.lstrip('#')}{alpha})"


def code(theme: dict[str, Any], cfg: dict[str, Any]) -> str:
    c, look = theme["colors"], cfg["appearance"]
    dark = theme["mode"] == "dark"
    conf = {
        "general": {"col": {"active_border": _rgba(c["accent"], "d9"), "inactive_border": _rgba(c["line"], "b3")}},
        "decoration": {
            "shadow": {"color": _rgba(c["shadow"], "8c" if dark else "47"), "color_inactive": _rgba(c["shadow"], "4d" if dark else "24")},
            "wobble": {"enabled": bool(look["fabric"] and look["motion"] == "full")},
        },
        "misc": {"background_color": _rgba(c["ground"])},
        "group": {
            "col": {"border_active": _rgba(c["accent"], "d9"), "border_inactive": _rgba(c["line"], "b3"),
                    "border_locked_active": _rgba(c["second"], "d9"), "border_locked_inactive": _rgba(c["line"], "b3")},
            "groupbar": {"text_color": _rgba(c["ink"]),
                         "col": {"active": _rgba(c["bloom"]), "inactive": _rgba(c["raised"]),
                                 "locked_active": _rgba(c["secondBloom"]), "locked_inactive": _rgba(c["raised"])}},
        },
    }
    return f'hl.config({hypr.lua(conf)})\nplisse.motion("{look["motion"]}")\n'


def apply(theme: dict[str, Any], cfg: dict[str, Any]) -> str:
    text = code(theme, cfg)
    paths.write(folder() / "theme.lua", "-- Generado por Plissé. Se reescribe al cambiar de tema.\n" + text)
    if not hypr.available():
        return "guardado; se aplicará al iniciar Hyprland"
    hypr.run(text)
    return "aplicado al instante"
