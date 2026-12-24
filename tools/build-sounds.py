#!/usr/bin/env python3
"""Compone los sonidos de Plissé en shell/sounds. El instalador los reparte además como tema de sonido.

Un solo instrumento, a medio camino entre una copa de cristal y un arpa, con un roce de abanico casi inaudible delante.
Todo sale de aquí, sin grabaciones: hacen falta numpy y ffmpeg, solo para volver a generarlos.
"""

from __future__ import annotations

import shutil
import subprocess
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "shell" / "sounds"
RATE = 48000

# Mi mayor con la séptima y la novena: abierto y cálido, sin la rotundidad de una tríada.
E5, GS5, B5, DS6, E6, FS6, GS6 = 659.26, 830.61, 987.77, 1244.51, 1318.51, 1479.98, 1661.22

# Cada parcial: cuántas veces la nota, cuánto pesa y cuánto dura frente a ella. Los que no son enteros dan el cristal; por
# eso se apagan enseguida y solo quedan en el toque.
PARTIALS = ((1.0, 1.0, 1.0), (2.0, 0.21, 0.55), (3.0, 0.065, 0.32), (2.756, 0.13, 0.13), (5.404, 0.05, 0.05))


def note(pitch: float, size: int, start: float, level: float, pan: float = 0.0, ring: float = 0.40) -> np.ndarray:
    """Una nota: el toque, su resonancia y, debajo, un hilo de voz que entra más despacio."""
    out = np.zeros((size, 2))
    first = int(start * RATE)
    t = np.arange(size - first) / RATE
    ring *= (880 / pitch) ** 0.5
    body = sum(w * np.exp(-t / (ring * d)) * np.sin(2 * np.pi * pitch * k * t) for k, w, d in PARTIALS)
    body *= 0.5 - 0.5 * np.cos(np.pi * np.minimum(1, t / 0.006))
    sway = 0.0022 * np.minimum(1, t / 0.35) * np.sin(2 * np.pi * 4.6 * t)
    voice = np.sin(2 * np.pi * pitch * t + sway * pitch / 4.6) * np.minimum(1, t / 0.07) ** 2 * np.exp(-t / (ring * 1.25))
    for side, cents in ((0, -2.2), (1, 2.2)):
        # A cada oído, un reflejo un pelo desafinado: brilla. Va por debajo de la nota para que en un altavoz solo no se anulen.
        gleam = np.exp(-t / ring) * np.minimum(1, t / 0.02) * np.sin(2 * np.pi * pitch * 2 ** (cents / 1200) * t)
        gain = np.sqrt(0.5 * (1 + (pan if side else -pan)))
        out[first:, side] = level * gain * (body + 0.20 * voice + 0.16 * gleam)
    return out


def band(x: np.ndarray, low: float, high: float) -> np.ndarray:
    """Filtro suave, sin fase: caídas de campana en vez de cortes."""
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    shape = 1 / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4)
    return np.fft.irfft(np.fft.rfft(x, axis=0) * shape[:, None], len(x), axis=0)


def fan(size: int, start: float, folds: int, gap: float, level: float, seed: int) -> np.ndarray:
    """Las varillas de un abanico al abrirse: soplos de papel, cada uno un poco más claro que el anterior."""
    noise = np.random.default_rng(seed)
    out = np.zeros((size, 2))
    for i in range(folds):
        first, span = int((start + i * gap) * RATE), int(0.05 * RATE)
        t = np.arange(span) / span
        puff = noise.standard_normal((span, 2)) * (np.sin(np.pi * t ** 0.55) ** 2)[:, None]
        out[first:first + span] += band(puff, 1800 + 350 * i, 5200 + 500 * i) * level * (0.6 + 0.4 * i / max(1, folds - 1))
    return out


def room(dry: np.ndarray, wet: float, tail: float = 0.26) -> np.ndarray:
    """Una sala pequeña con cortinas: aire alrededor, sin eco."""
    noise = np.random.default_rng(7)
    size = int(tail * 4 * RATE)
    t = np.arange(size) / RATE
    wall = band(noise.standard_normal((size, 2)) * np.exp(-t / tail)[:, None] * np.minimum(1, t / 0.012)[:, None], 260, 3600)
    wall /= np.sqrt((wall ** 2).sum(axis=0))
    full = len(dry) + size
    bounced = np.fft.irfft(np.fft.rfft(dry, full, axis=0) * np.fft.rfft(wall, full, axis=0), full, axis=0)[:len(dry)]
    return dry + wet * bounced


def finish(x: np.ndarray, loud: float, fade: float = 0.25) -> np.ndarray:
    """Bordes a cero y volumen parejo: `loud` son LUFS en el momento más fuerte (0,4 s), que en estas notas es casi la energía."""
    x = band(x, 170, 9000)
    end = int(fade * RATE)
    x[-end:] *= (0.5 + 0.5 * np.cos(np.linspace(0, np.pi, end)))[:, None]
    x[:96] *= np.linspace(0, 1, 96)[:, None]
    power = np.convolve((x ** 2).sum(axis=1), np.ones(int(0.4 * RATE)) / (0.4 * RATE)).max()
    return x * 10 ** ((loud - 10 * np.log10(power)) / 20)


def aviso() -> np.ndarray:
    """Dos notas que suben, la primera apenas apoyada, y un destello arriba."""
    n = int(1.5 * RATE)
    x = note(E5, n, 0.018, 0.42, -0.25, 0.26) + note(B5, n, 0.112, 1.0, 0.1, 0.42) + note(GS6, n, 0.206, 0.17, 0.35, 0.30)
    return finish(room(x + fan(n, 0.0, 3, 0.034, 0.075, 1), 0.17), -17)


def regreso() -> np.ndarray:
    """El abanico entero: cinco varillas que se abren y se quedan flotando."""
    n = int(2.1 * RATE)
    x = sum(note(p, n, 0.03 + 0.068 * i + 0.004 * i * i, l, -0.5 + 0.25 * i, r)
            for i, (p, l, r) in enumerate(((E5, 0.50, 0.40), (GS5, 0.52, 0.42), (B5, 0.62, 0.46), (DS6, 0.56, 0.46), (FS6, 0.62, 0.55))))
    return finish(room(x + fan(n, 0.0, 6, 0.058, 0.090, 2), 0.21), -17.5)


def urgente() -> np.ndarray:
    """Pide atención sin asustar: la misma llamada dos veces, la segunda un paso más arriba."""
    n = int(1.7 * RATE)
    x = note(B5, n, 0.01, 0.80, -0.2, 0.20) + note(GS5, n, 0.135, 0.72, 0.0, 0.24)
    x = x + note(B5, n, 0.43, 0.88, 0.0, 0.20) + note(E6, n, 0.555, 1.0, 0.2, 0.40)
    return finish(room(x, 0.15), -15)


def toque() -> np.ndarray:
    """Una gota: lo menor, y lo que hacen sonar los programas al confirmar algo."""
    n = int(0.75 * RATE)
    return finish(room(note(B5, n, 0.004, 1.0, 0.0, 0.16) + note(E6, n, 0.05, 0.22, 0.2, 0.14), 0.13), -23, 0.2)


SOUNDS = {"aviso": aviso, "regreso": regreso, "urgente": urgente, "toque": toque}


def main() -> None:
    shutil.rmtree(OUT, ignore_errors=True)
    OUT.mkdir(parents=True)
    for name, compose in SOUNDS.items():
        pcm = (np.clip(compose(), -1, 1) * 32767).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-",
                        "-c:a", "libvorbis", "-q:a", "6", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(OUT / f"{name}.oga")], input=pcm, check=True)
    print("\n".join(f"{p.name}: {p.stat().st_size / 1000:.1f} kB" for p in sorted(OUT.iterdir())))


if __name__ == "__main__":
    main()
