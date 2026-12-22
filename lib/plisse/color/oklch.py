"""Matemática de color en OKLab/OKLCH, sin dependencias.

Se trabaja en OKLCH porque su luminosidad es perceptual: dos colores con la
misma L se ven igual de claros, y eso permite diseñar una jerarquía una vez y
teñirla con cualquier fondo de pantalla.
"""

from __future__ import annotations

import math
from typing import NamedTuple


class LCH(NamedTuple):
    l: float  # noqa: E741  0 negro, 1 blanco
    c: float  # croma, ~0 gris, ~0.3 máximo saturado
    h: float  # tono en grados


def _lin(v: float) -> float:
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def _gam(v: float) -> float:
    return 12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055


LIN = [_lin(i / 255) for i in range(256)]


def lab_from_bytes(r: int, g: int, b: int) -> tuple[float, float, float]:
    lr, lg, lb = LIN[r], LIN[g], LIN[b]
    l = (0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb) ** (1 / 3)
    m = (0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb) ** (1 / 3)
    s = (0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb) ** (1 / 3)
    return (
        0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
    )


def lch_from_hex(value: str) -> LCH:
    value = value.lstrip("#")
    l, a, b = lab_from_bytes(*(int(value[i:i + 2], 16) for i in (0, 2, 4)))
    return LCH(l, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360)


def _linear_rgb(color: LCH) -> tuple[float, float, float]:
    a = color.c * math.cos(math.radians(color.h))
    b = color.c * math.sin(math.radians(color.h))
    l = (color.l + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m = (color.l - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (color.l - 0.0894841775 * a - 1.2914855480 * b) ** 3
    return (
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
    )


def in_gamut(color: LCH, eps: float = 1e-4) -> bool:
    return all(-eps <= v <= 1 + eps for v in _linear_rgb(color))


def fit(color: LCH) -> LCH:
    """Mete el color en sRGB bajando solo el croma: el tono y la luz se respetan."""
    l = min(max(color.l, 0.0), 1.0)
    color = LCH(l, max(color.c, 0.0), color.h % 360)
    if in_gamut(color):
        return color
    low, high = 0.0, color.c
    for _ in range(18):
        mid = (low + high) / 2
        if in_gamut(LCH(l, mid, color.h)):
            low = mid
        else:
            high = mid
    return LCH(l, low, color.h)


def rgb(color: LCH) -> tuple[int, int, int]:
    return tuple(round(255 * _gam(min(max(v, 0.0), 1.0))) for v in _linear_rgb(fit(color)))


def to_hex(color: LCH) -> str:
    return "#%02x%02x%02x" % rgb(color)


def luminance(value: str) -> float:
    value = value.lstrip("#")
    r, g, b = (LIN[int(value[i:i + 2], 16)] for i in (0, 2, 4))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a: str, b: str) -> float:
    """Relación de contraste WCAG 2.x entre dos colores hexadecimales."""
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def hue_distance(a: float, b: float) -> float:
    return abs((a - b + 180) % 360 - 180)


def hue_mix(a: float, b: float, t: float) -> float:
    return (a + ((b - a + 180) % 360 - 180) * t) % 360


def reach(color: LCH, against: list[str], ratio: float, lighter: bool) -> LCH:
    """Mueve la luminosidad lo justo para alcanzar `ratio` contra todos los fondos dados.

    Si el color ya cumple no se toca, así que el diseño manda y el contraste
    solo corrige.
    """
    def ok(c: LCH) -> bool:
        value = to_hex(c)
        return all(contrast(value, bg) >= ratio for bg in against)

    if ok(color):
        return color
    good, bad = (1.0 if lighter else 0.0), color.l
    if not ok(LCH(good, color.c, color.h)):
        return LCH(good, 0.0, color.h)
    for _ in range(20):
        mid = (good + bad) / 2
        if ok(LCH(mid, color.c, color.h)):
            good = mid
        else:
            bad = mid
    return LCH(good, color.c, color.h)
