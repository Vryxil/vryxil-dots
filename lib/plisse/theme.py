"""Orquesta el tema: elige semilla y modo, construye la paleta y la reparte."""

from __future__ import annotations

import fcntl
import json
from contextlib import contextmanager
from typing import Any

from . import VERSION, library, paths, settings
from .color import palette, presets
from .color.extract import Seed
from .targets import TARGETS


def palette_file():
    return paths.state() / "palette.json"


def report_file():
    return paths.state() / "theme-report.json"


@contextmanager
def _exclusive():
    """Un solo reparto a la vez. Quien espera relee el estado, así que gana el último cambio."""
    path = paths.runtime() / "theme.lock"
    with open(path, "w") as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        yield


def resolve(cfg: dict[str, Any]) -> tuple[Seed, str]:
    look = cfg["appearance"]
    wall = library.seed_of_current()
    seed = wall if look["source"] == "wallpaper" and wall else presets.PRESETS[look["preset"]]
    mode = look["mode"]
    if mode == "wallpaper":
        mode = "light" if wall and wall.light >= 0.62 else "dark"
    return seed, mode


def house_palettes() -> list[dict[str, Any]]:
    """Las paletas fijas tal como quedarían, para mostrarlas en Ajustes. Solo cambian con la versión."""
    try:
        last = json.loads(palette_file().read_text(encoding="utf-8"))
        if last["version"] == VERSION:
            return last["presets"]
    except (OSError, ValueError, KeyError, TypeError):
        pass
    keys = ("ground", "paper", "ink", "accent", "bloom", "second")
    out = []
    for key, seed in presets.PRESETS.items():
        modes = {m: palette.build(seed, m) for m in palette.MODES}
        out.append({"id": key, "name": presets.LABELS[key][0], "note": presets.LABELS[key][1],
                    **{m: {k: colors[k] for k in keys} for m, colors in modes.items()}})
    return out


def describe(cfg: dict[str, Any] | None = None) -> dict[str, Any]:
    """Paleta activa más la contraria, para que la interfaz pueda anticipar el cambio."""
    cfg = cfg or settings.load()
    seed, mode = resolve(cfg)
    accent = cfg["appearance"]["accent"]
    both = {m: palette.build(seed, m, accent) for m in palette.MODES}
    return {"mode": mode, "source": cfg["appearance"]["source"], "swatches": seed.swatches(),
            "colors": both[mode], "dark": both["dark"], "light": both["light"],
            "presets": house_palettes(), "version": VERSION}


def apply() -> dict[str, Any]:
    """Genera la paleta y la aplica en cada destino. Un destino que falla no detiene al resto."""
    with _exclusive():
        cfg = settings.load()
        theme = describe(cfg)
        paths.write(palette_file(), json.dumps(theme, indent=1))
        report = {}
        for name, target in TARGETS.items():
            try:
                report[name] = {"ok": True, "detail": target.apply(theme, cfg)}
            except Exception as error:  # noqa: BLE001 - el informe es justamente para esto
                report[name] = {"ok": False, "detail": f"{type(error).__name__}: {error}"}
        paths.write(report_file(), json.dumps(report, ensure_ascii=False, indent=1))
    return {"mode": theme["mode"], "report": report}
