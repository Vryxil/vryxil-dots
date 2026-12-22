"""Variables de color para la pantalla de bloqueo."""

from __future__ import annotations

from typing import Any

from .. import library
from . import hyprland
from ..paths import write


def apply(theme: dict[str, Any], cfg: dict[str, Any]) -> str:
    c = theme["colors"]
    rows = [f"${name} = rgba({c[key].lstrip('#')}{alpha})" for name, key, alpha in (
        ("ink", "ink", "ff"), ("ink2", "ink2", "ff"), ("ink3", "ink3", "ff"), ("ground", "ground", "ff"), ("paper", "paper", "ff"),
        ("line", "line", "ff"), ("accent", "accent", "ff"), ("bad", "bad", "ff"), ("scrim", "ground", "b8"))]
    rows.append(f"$wallpaper = {library.current().get('render', '')}")
    rows.append(f"$clock = {'%H:%M' if cfg['appearance']['clock24'] else '%-I:%M'}")
    write(hyprland.folder() / "hyprlock.conf", "# Generado por Plissé.\n" + "\n".join(rows) + "\n")
    return "listo para el próximo bloqueo"
