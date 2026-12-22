"""Sonido: lo que la interfaz no puede hacer sola.

El volumen, el silencio, el equilibrio y la salida predeterminada los maneja Quickshell hablando con PipeWire.
Aquí queda lo que no alcanza: los modos de cada tarjeta (HDMI, analógico, manos libres…), sus conectores, a qué
salida va cada aplicación, y las pruebas de altavoces y micrófono.
"""

from __future__ import annotations

import json
import math
import os
import shutil
import signal
import struct
import subprocess
import sys
import wave
from pathlib import Path
from typing import Any, Iterator

from . import paths
from .process import tie

RATE = 48000
KINDS = {"bluez5": "bluetooth", "usb": "usb"}


def _run(*args: str, timeout: float = 8) -> subprocess.CompletedProcess:
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=timeout, check=False)
    except FileNotFoundError:
        return subprocess.CompletedProcess(args, 127, "", f"falta {args[0]}")
    except subprocess.TimeoutExpired:
        return subprocess.CompletedProcess(args, 124, "", f"{args[0]} no responde")


# ---------------------------------------------------------------- estado
def _params(item: dict[str, Any], name: str) -> list[dict[str, Any]]:
    return [p for p in ((item.get("info") or {}).get("params") or {}).get(name, []) if isinstance(p, dict)]


def _props(item: dict[str, Any]) -> dict[str, Any]:
    return (item.get("info") or {}).get("props") or {}


def describe(objects: list[dict[str, Any]]) -> dict[str, Any]:
    """Del volcado de PipeWire, lo que se puede elegir: tarjetas con sus modos y nodos con sus conectores."""
    cards, nodes, targets, names = {}, {}, {}, {}
    for item in objects:
        props = _props(item)
        if item.get("type", "").endswith(":Node"):
            for key in (str(item["id"]), str(props.get("object.serial", ""))):
                names.setdefault(key, props.get("node.name", ""))
            names[props.get("node.name", "")] = props.get("node.name", "")
        elif item.get("type", "").endswith(":Metadata") and item.get("props", {}).get("metadata.name", "default") == "default":
            for row in item.get("metadata", []):
                if row.get("key") in ("target.object", "target.node") and str(row.get("value")) != "-1":
                    targets[row["subject"]] = str(row["value"])
    for item in objects:
        props = _props(item)
        if not item.get("type", "").endswith(":Device") or props.get("media.class") != "Audio/Device":
            continue
        now = next(iter(_params(item, "Profile")), {}).get("index", -1)
        modes = [{"index": p["index"], "name": p.get("description") or p.get("name", ""), "off": p.get("name") == "off"}
                 for p in _params(item, "EnumProfile") if p.get("available") != "no" or p["index"] == now]
        cards[item["id"]] = {"id": item["id"], "name": props.get("device.description") or props.get("device.nick") or props.get("device.name", "Tarjeta"),
                             "kind": KINDS.get(props.get("device.api"), KINDS.get(props.get("device.bus"), "card")), "mode": now, "modes": modes}
    for item in objects:
        props = _props(item)
        media = props.get("media.class", "")
        if not item.get("type", "").endswith(":Node"):
            continue
        if media in ("Audio/Sink", "Audio/Source", "Audio/Duplex") and props.get("device.id") in cards:
            card = next(i for i in objects if i["id"] == props["device.id"])
            slot, way = props.get("card.profile.device", -1), "Input" if media == "Audio/Source" else "Output"
            now = next((r["index"] for r in _params(card, "Route") if r.get("device") == slot and r.get("direction") == way), -1)
            ports = [{"index": r["index"], "name": r.get("description") or r.get("name", ""), "plugged": r.get("available") != "no"}
                     for r in _params(card, "EnumRoute") if r.get("direction") == way and slot in r.get("devices", [slot])]
            nodes[item["id"]] = {"card": props["device.id"], "port": now, "ports": ports}
        elif media.startswith("Stream/") and item["id"] in targets:
            nodes[item["id"]] = {"target": names.get(targets[item["id"]], "")}
    return {"cards": list(cards.values()), "nodes": {str(k): v for k, v in nodes.items()}}


def status() -> dict[str, Any]:
    done = _run("pw-dump")
    if done.returncode:
        raise RuntimeError("PipeWire no está en marcha: sin él no se puede ajustar el sonido")
    return describe(json.loads(done.stdout or "[]"))


def updates(stream) -> Iterator[list[dict[str, Any]]]:
    """`pw-dump -m` escribe una lista JSON por cada cambio, sin separador: cada una acaba en una línea que solo tiene «]»."""
    text: list[str] = []
    for line in stream:
        text.append(line)
        if line.rstrip("\n") == "]":
            yield json.loads("".join(text))
            text.clear()


def watch() -> None:
    """Cuenta el estado cada vez que cambia: enchufar unos auriculares se ve al momento, sin preguntar cada poco."""
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    tie()
    objects: dict[int, dict[str, Any]] = {}
    last = ""
    source = subprocess.Popen(["pw-dump", "-m"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, preexec_fn=tie)
    try:
        for batch in updates(source.stdout):
            for item in batch:
                if item.get("info") is None and "metadata" not in item:
                    objects.pop(item["id"], None)
                else:
                    objects[item["id"]] = item
            now = json.dumps(describe(list(objects.values())), ensure_ascii=False)
            if now != last:
                print(now, flush=True)
                last = now
    except BrokenPipeError:
        os.dup2(os.open(os.devnull, os.O_WRONLY), 1)
    finally:
        source.terminate()


# ---------------------------------------------------------------- cambios
def _wpctl(*args: str) -> None:
    done = _run("wpctl", *args)
    if done.returncode or done.stderr.strip().startswith(("Error", "Node", "Object", "Translate")):
        raise RuntimeError((done.stderr or done.stdout).strip().splitlines()[-1] if (done.stderr or done.stdout).strip() else "WirePlumber no ha aceptado el cambio")


def mode(card: int, index: int) -> None:
    now = next((c for c in status()["cards"] if c["id"] == card), None)
    if not now or index not in [m["index"] for m in now["modes"]]:
        raise ValueError("esa tarjeta no tiene ese modo")
    _wpctl("set-profile", str(card), str(index))


def port(node: int, index: int) -> None:
    now = status()["nodes"].get(str(node))
    if not now or index not in [p["index"] for p in now.get("ports", [])]:
        raise ValueError("ese dispositivo no tiene ese conector")
    _wpctl("set-route", str(node), str(index))


def move(stream: int, target: str) -> None:
    """Manda una aplicación a una salida (o entrada) concreta; «auto» la devuelve a la predeterminada."""
    if target == "auto":
        done = _run("pw-metadata", "-d", str(stream), "target.object")
        _run("pw-metadata", "-d", str(stream), "target.node")
    else:
        objects = json.loads(_run("pw-dump").stdout or "[]")
        serial = next((_props(i).get("object.serial") for i in objects if i.get("type", "").endswith(":Node") and _props(i).get("node.name") == target), None)
        if serial is None:
            raise ValueError(f"no hay ningún dispositivo «{target}»")
        done = _run("pw-metadata", str(stream), "target.object", str(serial), "Spa:Id")
    if done.returncode:
        raise RuntimeError(done.stderr.strip() or "PipeWire no ha aceptado el cambio")


# ---------------------------------------------------------------- pruebas
def tone(side: str) -> bytes:
    """Dos notas suaves, como dos golpes en madera, solo por el lado pedido."""
    left, right = {"left": (1, 0), "right": (0, 1), "both": (1, 1)}[side]
    out = bytearray()
    for n in range(int(RATE * 1.1)):
        t, value = n / RATE, 0.0
        for start, pitch in ((0.0, 392.0), (0.2, 587.33)):
            if t >= start:
                d = t - start
                value += math.exp(-6.5 * d) * min(1, d / 0.004) * (math.sin(2 * math.pi * pitch * d) + 0.22 * math.exp(-14 * d) * math.sin(6 * math.pi * pitch * d))
        level = int(max(-1, min(1, value * 0.34)) * 32767)
        out += struct.pack("<hh", level * left, level * right)
    return bytes(out)


def _cat() -> None:
    if not shutil.which("pw-cat"):
        raise RuntimeError("Falta pipewire-audio para reproducir la prueba: sudo pacman -S pipewire-audio")


def test(side: str, sink: str = "") -> None:
    if side not in ("left", "right", "both"):
        raise ValueError("uso: plisse sound test left|right|both [salida]")
    _cat()
    path = paths.runtime() / f"prueba-{side}.wav"
    if not path.exists():
        with wave.open(str(path), "wb") as f:
            f.setnchannels(2); f.setsampwidth(2); f.setframerate(RATE)
            f.writeframes(tone(side))
    done = _run("pw-cat", "-p", *(["--target", sink] if sink else []), "-P", "media.name=Prueba", str(path), timeout=6)
    if done.returncode:
        raise RuntimeError(done.stderr.strip().splitlines()[-1] if done.stderr.strip() else "No se ha podido reproducir la prueba")


def echo(source: str = "", seconds: float = 4) -> None:
    """Graba unos segundos y los devuelve por la salida. La grabación no sale de la memoria y se borra al acabar."""
    _cat()
    path = Path(paths.runtime()) / "eco.wav"
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    tie()
    aim = ["--target", source] if source else []
    work: subprocess.Popen | None = None
    try:
        work = subprocess.Popen(["pw-cat", "-r", *aim, "-P", "media.name=Prueba", str(path)], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True, preexec_fn=tie)
        print("grabando", flush=True)
        try:
            work.wait(seconds)
            raise RuntimeError((work.stderr.read().strip().splitlines() or ["No se ha podido grabar"])[-1])
        except subprocess.TimeoutExpired:
            work.send_signal(signal.SIGINT)
            work.wait(3)
        print("oyendo", flush=True)
        work = subprocess.Popen(["pw-cat", "-p", "-P", "media.name=Prueba", str(path)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, preexec_fn=tie)
        work.wait(seconds + 4)
    finally:
        if work and work.poll() is None:
            work.terminate()
        path.unlink(missing_ok=True)
