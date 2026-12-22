"""Colores de Kitty. Las ventanas abiertas se recargan con SIGUSR1."""

from __future__ import annotations

import os
import signal
from pathlib import Path
from typing import Any

from .. import paths


def file() -> Path:
    return paths.config_home() / "kitty" / "plisse" / "colors.conf"


def code(theme: dict[str, Any]) -> str:
    c = theme["colors"]
    rows = {
        "foreground": c["ink"], "background": c["ground"],
        "cursor": c["accent"], "cursor_text_color": c["onAccent"],
        "selection_background": c["bloom"], "selection_foreground": c["onBloom"],
        "url_color": c["second"],
        "active_border_color": c["accent"], "inactive_border_color": c["line"], "bell_border_color": c["warn"],
        "tab_bar_background": c["ground"], "tab_bar_margin_color": c["ground"],
        "active_tab_background": c["bloom"], "active_tab_foreground": c["onBloom"],
        "inactive_tab_background": c["ground"], "inactive_tab_foreground": c["ink3"],
        "wayland_titlebar_color": c["ground"],
        "scrollbar_handle_color": c["ink3"], "scrollbar_track_color": c["ground"],
        "mark1_background": c["bloom"], "mark1_foreground": c["onBloom"],
        "mark2_background": c["secondBloom"], "mark2_foreground": c["ink"],
        **{f"color{i}": c[f"ansi{i}"] for i in range(16)},
    }
    body = "\n".join(f"{k:<26}{v}" for k, v in rows.items())
    return f"# Generado por Plissé. Se reescribe al cambiar de tema.\n{body}\n"


def running() -> list[int]:
    """Procesos principales de Kitty de este usuario (sin tocar los kittens)."""
    found = []
    for proc in Path("/proc").iterdir():
        if proc.name.isdigit():
            try:
                if proc.stat().st_uid == os.getuid() and (proc / "comm").read_text().strip() == "kitty":
                    found.append(int(proc.name))
            except OSError:
                continue
    return found


def apply(theme: dict[str, Any], cfg: dict[str, Any]) -> str:
    changed = paths.write(file(), code(theme))
    windows = running()
    if changed:
        for pid in windows:
            try:
                os.kill(pid, signal.SIGUSR1)
            except ProcessLookupError:
                pass
    return "aplicado en las terminales abiertas" if windows else "guardado para la próxima terminal"
