"""Lee una imagen y la resume en una semilla cromática."""

from __future__ import annotations

import math
from dataclasses import asdict, dataclass, field
from pathlib import Path

from .oklch import LCH, hue_distance, lab_from_bytes, to_hex

SAMPLE = 112        # lado mayor de la muestra: suficiente para el color, rápido en Python puro
GREY = 0.022        # por debajo de este croma un píxel se considera neutro
ROSE = 18.0         # tono de la casa, para fondos sin color


@dataclass
class Seed:
    """Lo único que el resto del sistema necesita saber de un fondo."""

    light: float = 0.5              # luminosidad media, 0-1
    neutral_h: float = 60.0         # tono de los grises
    neutral_c: float = 0.008
    accents: list[list[float]] = field(default_factory=list)   # [L, C, H, peso], de mejor a peor

    def to_dict(self) -> dict:
        return asdict(self)

    @classmethod
    def from_dict(cls, raw: dict) -> "Seed":
        return cls(float(raw["light"]), float(raw["neutral_h"]), float(raw["neutral_c"]),
                   [[float(v) for v in a] for a in raw["accents"]])

    def swatches(self) -> list[str]:
        return [to_hex(LCH(l, c, h)) for l, c, h, _ in self.accents]


def from_pixels(pixels) -> Seed:
    bins = [[0.0, 0.0, 0.0, 0.0] for _ in range(36)]    # peso, ΣL, Σa, Σb por cada 10° de tono
    total = light = na = nb = nw = 0.0
    for r, g, b in pixels:
        l, a, bb = lab_from_bytes(r, g, b)
        c = math.hypot(a, bb)
        total += 1
        light += l
        # Los neutros mandan en el tinte de las superficies; los extremos no aportan tono fiable.
        w = max(0.0, 1 - c / 0.09) * (0.15 + min(l, 1 - l)) * 2
        na, nb, nw = na + a * w, nb + bb * w, nw + w
        if c > GREY and 0.08 < l < 0.97:
            # Croma con rendimiento decreciente: un punto neón no debe secuestrar la paleta.
            weight = min(c, 0.16) ** 0.8 * (1 - abs(l - 0.62) * 0.9)
            slot = bins[int(math.degrees(math.atan2(bb, a)) % 360 // 10)]
            slot[0] += weight
            slot[1] += l * weight
            slot[2] += a * weight
            slot[3] += bb * weight
    if not total:
        return Seed(accents=[[0.7, 0.05, ROSE, 1.0]])

    # Suaviza el histograma circular y se queda con los picos.
    smooth = [bins[i][0] + 0.55 * (bins[i - 1][0] + bins[(i + 1) % 36][0]) for i in range(36)]
    found = []
    for i in range(36):
        if smooth[i] > 0 and smooth[i] >= smooth[i - 1] and smooth[i] > smooth[(i + 1) % 36]:
            group = [bins[i - 1], bins[i], bins[(i + 1) % 36]]
            w = sum(s[0] for s in group)
            l, a, bb = (sum(s[k] for s in group) / w for k in (1, 2, 3))
            found.append([l, math.hypot(a, bb), math.degrees(math.atan2(bb, a)) % 360, smooth[i]])
    found.sort(key=lambda s: -s[3])

    accents: list[list[float]] = []
    top = found[0][3] if found else 1.0
    for cand in found:
        if cand[3] >= top * 0.02 and all(hue_distance(cand[2], a[2]) >= 24 for a in accents):
            accents.append([round(cand[0], 4), round(cand[1], 4), round(cand[2], 1), round(cand[3] / top, 3)])
        if len(accents) == 5:
            break
    coloured = sum(b[0] for b in bins) / total
    if not accents or coloured < 0.0012:        # imagen monocroma: entra el color de la casa
        accents = [[0.72, 0.055, ROSE, 1.0]] + accents[:2]

    nc = math.hypot(na, nb) / nw if nw else 0.0
    nh = math.degrees(math.atan2(nb, na)) % 360 if nc > 0.002 else 60.0
    return Seed(round(light / total, 4), round(nh, 1), round(nc, 4), accents)


def from_image(image) -> Seed:
    """`image` es una PIL.Image ya abierta."""
    image = image.convert("RGB")
    image.thumbnail((SAMPLE, SAMPLE))
    raw = image.tobytes()
    return from_pixels(zip(raw[0::3], raw[1::3], raw[2::3]))


def from_file(path: Path) -> Seed:
    from PIL import Image, ImageOps

    with Image.open(path) as image:
        image.draft("RGB", (SAMPLE * 2, SAMPLE * 2))
        return from_image(ImageOps.exif_transpose(image))
