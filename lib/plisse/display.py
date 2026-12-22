"""Pantallas: leer, validar, probar con red de seguridad y guardar.

El guardián de la prueba es un proceso aparte. Si la imagen se pierde, la
interfaz se cierra o nadie confirma, el guardián restaura la disposición
anterior igualmente.
"""

from __future__ import annotations

import json
import os
import signal
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

from . import hypr, paths, shell

TIMEOUT = 15


def saved_file() -> Path:
    return paths.config_home() / "hypr" / "plisse" / "generated" / "monitors.lua"


def _trial_file() -> Path:
    return paths.runtime() / "display-trial.json"


def scales(width: int, height: int) -> list[float]:
    """Escalas que dan píxeles lógicos enteros; Hyprland rechaza las demás."""
    out = []
    for step in range(60, 361):                         # múltiplos de 1/120, de 0.5 a 3
        if width * 120 % step == 0 and height * 120 % step == 0 and height * 120 / step >= 480:
            out.append(round(step / 120, 6))
    return out


def _modes(raw: list[str]) -> list[dict[str, Any]]:
    seen, out = set(), []
    for text in raw:
        try:
            size, hz = text.removesuffix("Hz").split("@")
            w, h = (int(v) for v in size.split("x"))
            mode = {"width": w, "height": h, "hz": round(float(hz), 2)}
        except ValueError:
            continue
        key = (w, h, mode["hz"])
        if key not in seen:
            seen.add(key)
            out.append(mode)
    return sorted(out, key=lambda m: (-m["width"] * m["height"], -m["width"], -m["hz"]))


def layout() -> list[dict[str, Any]]:
    """Estado real de las pantallas, en el formato que usa la interfaz."""
    out = []
    for m in hypr.query("monitors all"):
        modes = _modes(m.get("availableModes", []))
        w, h, hz = m["width"], m["height"], round(m["refreshRate"], 2)
        if w and not any((x["width"], x["height"]) == (w, h) and abs(x["hz"] - hz) < .06 for x in modes):
            modes.insert(0, {"width": w, "height": h, "hz": hz})
        mirror = m.get("mirrorOf", "none")
        vrr = m.get("vrr", False)
        out.append({
            "output": m["name"], "label": " ".join(x for x in (m.get("make", ""), m.get("model", "")) if x).strip() or m["name"],
            "width": w, "height": h, "hz": hz, "x": m["x"], "y": m["y"], "scale": round(m["scale"], 6),
            "transform": m["transform"], "enabled": not m.get("disabled", False),
            "vrr": int(vrr), "bitdepth": 10 if "101010" in m.get("currentFormat", "") else 8,
            "mirror": "" if mirror in ("none", "", None) else str(mirror),
            "modes": modes, "scales": {f"{x['width']}x{x['height']}": scales(x["width"], x["height"]) for x in modes},
            "physical": [m.get("physicalWidth", 0), m.get("physicalHeight", 0)],
        })
    # `mirrorOf` puede ser un identificador numérico; se traduce a nombre.
    ids = {str(m["id"]): m["name"] for m in hypr.query("monitors all")}
    for item in out:
        item["mirror"] = ids.get(item["mirror"], item["mirror"])
    return out


def logical(m: dict[str, Any]) -> tuple[int, int]:
    w, h = round(m["width"] / m["scale"]), round(m["height"] / m["scale"])
    return (h, w) if m["transform"] % 2 else (w, h)


def check(wanted: list[dict[str, Any]]) -> None:
    """Rechaza disposiciones que dejarían el equipo sin imagen o que Hyprland no acepta."""
    real = {m["output"]: m for m in layout()}
    active = [m for m in wanted if m["enabled"] and not m["mirror"]]
    if not active:
        raise ValueError("Debe quedar al menos una pantalla encendida")
    for m in wanted:
        if m["output"] not in real:
            raise ValueError(f"La pantalla {m['output']} ya no está conectada")
        if not m["enabled"]:
            continue
        known = real[m["output"]]["modes"]
        if known and not any((x["width"], x["height"]) == (m["width"], m["height"]) and abs(x["hz"] - m["hz"]) < .06 for x in known):
            raise ValueError(f"{m['output']} no ofrece {m['width']} × {m['height']} a {m['hz']} Hz")
        if min(abs(m["scale"] - s) for s in (scales(m["width"], m["height"]) or [1])) > 1e-3:
            raise ValueError(f"La escala {m['scale']:g} no es válida para {m['width']} × {m['height']}")
        if m["mirror"] and (m["mirror"] == m["output"] or m["mirror"] not in {a["output"] for a in active}):
            raise ValueError(f"{m['output']} no puede duplicar a {m['mirror']}")
    for i, a in enumerate(active):
        aw, ah = logical(a)
        for b in active[i + 1:]:
            bw, bh = logical(b)
            if a["x"] < b["x"] + bw and b["x"] < a["x"] + aw and a["y"] < b["y"] + bh and b["y"] < a["y"] + ah:
                raise ValueError(f"{a['output']} y {b['output']} se superponen")


def rule(m: dict[str, Any]) -> str:
    if not m["enabled"]:
        return f"hl.monitor({hypr.lua({'output': m['output'], 'disabled': True})})"
    spec: dict[str, Any] = {
        "output": m["output"], "disabled": False, "mode": f"{m['width']}x{m['height']}@{m['hz']:g}",
        "position": f"{m['x']}x{m['y']}", "scale": m["scale"], "transform": m["transform"],
        "vrr": m["vrr"], "bitdepth": m["bitdepth"],
    }
    if m["mirror"]:
        spec["mirror"] = m["mirror"]
    return f"hl.monitor({hypr.lua(spec)})"


def _push(monitors: list[dict[str, Any]]) -> None:
    # Primero se encienden las que quedan y después se apagan las demás.
    for m in sorted(monitors, key=lambda m: not m["enabled"]):
        hypr.run(rule(m))


def _alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
        return True
    except (ProcessLookupError, PermissionError):
        return False


def trial() -> dict[str, Any] | None:
    try:
        data = json.loads(_trial_file().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if not _alive(data["guard"]):
        return None
    return data


def _announce() -> None:
    """Pide a la interfaz que muestre u oculte la cuenta atrás. Sin interfaz, el guardián basta."""
    try:
        shell.call("trial", "refresh")
    except (RuntimeError, subprocess.TimeoutExpired):
        pass


def attempt(wanted: list[dict[str, Any]], timeout: int = TIMEOUT) -> dict[str, Any]:
    """Aplica en vivo y deja armado el guardián. No guarda nada todavía."""
    if trial():
        raise ValueError("Ya hay una prueba en curso")
    check(wanted)
    before = layout()
    # El guardián nace antes de tocar la pantalla: si algo se cuelga a mitad, ya está vigilando.
    guard = subprocess.Popen([sys.executable, "-m", "plisse", "display", "guard", str(timeout)], stdin=subprocess.PIPE,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, text=True)
    data = {"guard": guard.pid, "until": time.time() + timeout, "timeout": timeout, "before": before, "wanted": wanted}
    paths.write(_trial_file(), json.dumps(data), 0o600)
    assert guard.stdin
    guard.stdin.write(json.dumps(before))
    guard.stdin.close()
    try:
        _push(wanted)
    except hypr.HyprError:
        revert()
        raise
    _announce()
    return {"timeout": timeout}


def guard(timeout: int) -> None:
    """Espera; si nadie lo detiene, restaura. Vive en su propia sesión de procesos."""
    before = json.loads(sys.stdin.read())
    signal.signal(signal.SIGHUP, signal.SIG_IGN)
    time.sleep(timeout)
    _trial_file().unlink(missing_ok=True)
    _push(before)
    _announce()


def _disarm() -> dict[str, Any]:
    data = trial()
    if not data:
        raise ValueError("No hay ninguna prueba en curso")
    os.kill(data["guard"], signal.SIGTERM)
    _trial_file().unlink(missing_ok=True)
    return data


def confirm() -> None:
    save(_disarm()["wanted"])
    _announce()


def revert() -> None:
    _push(_disarm()["before"])
    _announce()


def save(monitors: list[dict[str, Any]]) -> None:
    body = "\n".join(rule(m) for m in monitors)
    paths.write(saved_file(), f"-- Generado por Plissé › Ajustes › Pantalla.\n{body}\n")


def parse(text: str) -> list[dict[str, Any]]:
    """Valida el JSON que llega de la interfaz y descarta lo que no se use."""
    kinds = {"output": str, "enabled": bool, "width": int, "height": int, "hz": (int, float), "x": int, "y": int,
             "scale": (int, float), "transform": int, "vrr": int, "bitdepth": int, "mirror": str}
    out = []
    for raw in json.loads(text):
        item = {}
        for key, kind in kinds.items():
            value = raw.get(key)
            if not isinstance(value, kind) or (kind is int and isinstance(value, bool)):
                raise ValueError(f"dato no válido en «{key}»")
            item[key] = value
        if item["transform"] not in range(8) or item["vrr"] not in range(4) or item["bitdepth"] not in (8, 10) or item["scale"] <= 0:
            raise ValueError("opción de pantalla fuera de rango")
        out.append(item)
    if not out:
        raise ValueError("falta la lista de pantallas")
    return out
