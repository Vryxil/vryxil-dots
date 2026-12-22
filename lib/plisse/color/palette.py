"""De una semilla a la paleta completa del escritorio.

La luminosidad de cada papel está diseñada a mano para cada modo; la semilla
solo aporta tono y una pizca de croma. Después, cada pareja texto/fondo se
comprueba y, si hace falta, se corrige con `reach`. El resultado es legible con
cualquier imagen.
"""

from __future__ import annotations

from .extract import Seed
from .oklch import LCH, contrast, fit, hue_distance, hue_mix, lch_from_hex, reach, to_hex

MODES = ("dark", "light")

# Parejas que el sistema garantiza (y que comprueban las pruebas).
GUARANTEES = [
    ("ink", "ground", 11.0), ("ink", "paper", 11.0), ("ink", "raised", 9.0), ("ink", "sunken", 9.0),
    ("ink2", "paper", 7.0), ("ink2", "raised", 5.5), ("ink2", "sunken", 5.5),
    ("ink3", "paper", 4.5), ("ink3", "raised", 4.5), ("ink3", "sunken", 4.5), ("ink3", "ground", 4.5),
    ("accent", "paper", 4.5), ("accent", "raised", 4.5), ("accent", "ground", 4.5), ("onAccent", "accent", 4.5),
    ("second", "paper", 4.5), ("onBloom", "bloom", 7.0), ("onVeil", "veil", 7.0),
    ("good", "paper", 4.5), ("warn", "paper", 4.5), ("bad", "paper", 4.5), ("onBad", "bad", 4.5),
]


def _mute(c: float, h: float) -> float:
    """Croma de la casa: empolvado. Los verdes y amarillos ácidos se contienen más."""
    c = min(max(0.034 + 0.42 * c, 0.016), 0.098)
    if hue_distance(h, 128) < 45:
        c = min(c, 0.070)
    return c


def _pick(seed: Seed, accent: str | int) -> tuple[LCH, LCH]:
    """Elige acento y segundo color. `accent`: "auto", un índice o un color hexadecimal."""
    options = [LCH(*a[:3]) for a in seed.accents] or [LCH(0.7, 0.05, 18)]
    if isinstance(accent, str) and accent.startswith("#"):
        try:
            first = lch_from_hex(accent)
        except ValueError:
            first = options[0]
    else:
        index = int(accent) if str(accent).isdigit() else 0
        first = options[min(index, len(options) - 1)]
    others = [o for o in options if hue_distance(o.h, first.h) >= 30]
    # Sin un segundo tono claro en la imagen se usa un vecino hacia el malva o el champagne.
    second = others[0] if others else LCH(first.l, first.c * 0.8, (first.h + (-42 if hue_distance(first.h, 330) > 50 else 95)) % 360)
    return first, second


def build(seed: Seed, mode: str = "dark", accent: str | int = "auto") -> dict[str, str]:
    dark = mode == "dark"
    first, second = _pick(seed, accent)
    # Las superficies heredan el tono del fondo, templado hacia el papel cálido.
    nh = hue_mix(seed.neutral_h, first.h, 0.30)
    nc = min(max(seed.neutral_c * 0.75, 0.0045), 0.015)
    ac, sc = _mute(first.c, first.h), _mute(second.c, second.h) * 0.9

    def tone(l: float, c: float = 1.0) -> LCH:
        return fit(LCH(l, nc * c, nh))

    if dark:
        surfaces = dict(ground=tone(.158, .9), paper=tone(.203), raised=tone(.248, 1.1), sunken=tone(.172), line=tone(.325, 1.2))
        ink, ink2, ink3 = tone(.945, .8), tone(.800, 1.1), tone(.660, 1.2)
    else:
        surfaces = dict(ground=tone(.918, 1.15), paper=tone(.964, .8), raised=tone(.986, .5), sunken=tone(.932), line=tone(.845, 1.5))
        ink, ink2, ink3 = tone(.235, 1.6), tone(.395, 1.6), tone(.515, 1.6)

    p = {name: to_hex(color) for name, color in surfaces.items()}
    solid = [p["paper"], p["raised"], p["sunken"]]
    every = [*solid, p["ground"]]
    p["ink"] = to_hex(reach(ink, every, 11.0, dark))
    p["ink2"] = to_hex(reach(ink2, every, 7.0, dark))
    p["ink3"] = to_hex(reach(ink3, every, 4.6, dark))

    # Acento: legible como texto. Bloom: el mismo tono como relleno suave. Velo: un susurro.
    l_acc, l_bloom, l_veil = (.795, .405, .285) if dark else (.520, .835, .915)
    accent_c = reach(LCH(l_acc, ac, first.h), every, 4.6, dark)
    p["accent"] = to_hex(accent_c)
    p["onAccent"] = to_hex(reach(LCH(.20 if dark else .985, .02, first.h), [p["accent"]], 4.6, not dark))
    p["bloom"] = to_hex(LCH(l_bloom, ac * (.80 if dark else .72), first.h))
    p["onBloom"] = to_hex(reach(LCH(.95 if dark else .26, .025, first.h), [p["bloom"]], 7.2, dark))
    p["veil"] = to_hex(LCH(l_veil, ac * .38, first.h))
    p["onVeil"] = to_hex(reach(LCH(.93 if dark else .30, .025, first.h), [p["veil"]], 7.2, dark))
    p["second"] = to_hex(reach(LCH(.770 if dark else .540, sc, second.h), every, 4.6, dark))
    p["secondBloom"] = to_hex(LCH(.390 if dark else .845, sc * .75, second.h))

    # Semánticos: reconocibles, pero inclinados hacia el acento para no romper la familia.
    for name, hue, c in (("good", 150, .075), ("warn", 72, .085), ("bad", 22, .108)):
        p[name] = to_hex(reach(LCH(.780 if dark else .520, c, hue_mix(hue, first.h, .10)), every, 4.6, dark))
    p["onBad"] = to_hex(reach(LCH(.18 if dark else .985, .02, 22), [p["bad"]], 4.6, not dark))

    # Escenario de la galería: más teñido, para que cada fondo tenga su propia luz.
    p["stage"] = to_hex(LCH(.185 if dark else .885, min(.012 + first.c * .16, .030), first.h))
    p["shadow"] = to_hex(LCH(.05 if dark else .30, .02, nh))
    p.update(_ansi(p, first.h, dark))
    return p


def _ansi(p: dict[str, str], accent_h: float, dark: bool) -> dict[str, str]:
    """Dieciséis colores de terminal con la misma luz percibida y el mismo polvo."""
    bg = [p["ground"], p["paper"]]
    base, bright = (.735, .830) if dark else (.500, .420)
    hues = dict(red=(20, .115), green=(145, .075), yellow=(80, .085), blue=(262, .075), magenta=(335, .080), cyan=(205, .055))
    out = {}
    for i, (h, c) in enumerate(hues.values(), start=1):
        h = hue_mix(h, accent_h, .12)
        out[f"ansi{i}"] = to_hex(reach(LCH(base, c, h), bg, 4.6, dark))
        out[f"ansi{i + 8}"] = to_hex(reach(LCH(bright, c * .92, h), bg, 4.6, dark))
    neutral = lch_from_hex(p["ink3"])
    # 0/8 y 7/15 siguen la convención: "negro" se funde con el fondo, "blanco" es texto.
    out["ansi0"] = p["raised"] if dark else p["ink"]
    out["ansi8"] = to_hex(reach(LCH(.600 if dark else .560, neutral.c, neutral.h), bg, 4.6, dark))
    out["ansi7"] = p["ink2"] if dark else to_hex(reach(LCH(.62, neutral.c, neutral.h), bg, 3.0, False))
    out["ansi15"] = p["ink"] if dark else p["line"]
    return out


def audit(p: dict[str, str]) -> list[tuple[str, str, float, float]]:
    """Parejas que no llegan a su mínimo (debería estar siempre vacía)."""
    return [(a, b, round(contrast(p[a], p[b]), 2), want) for a, b, want in GUARANTEES if contrast(p[a], p[b]) < want - 0.01]
