"""Ficha del proyecto y del equipo para Ajustes › Acerca de."""

from __future__ import annotations

import platform
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any

from . import NAME, VERSION, hypr


def _version(name: str, *command: str) -> str:
    if not shutil.which(command[0]):
        return name
    try:
        out = subprocess.run(command, capture_output=True, text=True, timeout=4, check=False).stdout
    except (OSError, subprocess.TimeoutExpired):
        return name
    found = re.search(r"\d+\.\d+(?:\.\d+)?", out)
    return f"{name} {found[0]}" if found else name


def info() -> dict[str, Any]:
    system = []
    try:
        release = dict(line.split("=", 1) for line in Path("/etc/os-release").read_text().splitlines() if "=" in line)
        system.append(release.get("PRETTY_NAME", "Linux").strip('"'))
    except OSError:
        pass
    system.append("Linux " + platform.release().split("-")[0])
    if hypr.available():
        try:
            system += [m["model"] or m["name"] for m in hypr.query("monitors")]
        except hypr.HyprError:
            pass
    return {
        "name": NAME, "version": VERSION, "system": system,
        "stack": [_version("Hyprland", "Hyprland", "--version"), _version("Quickshell", "quickshell", "--version"),
                  f"Python {platform.python_version()}", _version("cliphist", "cliphist", "version"), _version("Kitty", "kitty", "--version"), "Dolphin"],
    }
