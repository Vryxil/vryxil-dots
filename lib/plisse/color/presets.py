"""Paletas de la casa, para quien no quiera colores derivados del fondo.

Cada una es una semilla igual que la que sale de una imagen, de modo que pasa
por el mismo motor: mismos dos modos, mismas garantías de contraste.
"""

from __future__ import annotations

from .extract import Seed

#        nombre visible, descripción,                       neutro (tono, croma)   acentos [L, C, H, peso]
_RAW = {
    "marfil":   ("Marfil",   "Papel cálido y rosa empolvado",  (68, 0.012), [(.72, .070, 22), (.62, .045, 330), (.78, .060, 78)]),
    "malva":    ("Malva",    "Seda malva y champagne",         (345, 0.012), [(.66, .070, 340), (.76, .060, 75), (.62, .055, 300)]),
    "lavanda":  ("Lavanda",  "Lavanda apagada y ciruela",      (300, 0.012), [(.68, .070, 298), (.70, .060, 5), (.74, .040, 250)]),
    "champagne": ("Champagne", "Oro pálido y terracota suave", (80, 0.014), [(.76, .070, 78), (.66, .070, 40), (.60, .050, 345)]),
    "piedra":   ("Piedra",   "Gris piedra, casi sin color",    (70, 0.005), [(.66, .022, 60), (.64, .020, 330), (.70, .024, 110)]),
    "salvia":   ("Salvia",   "Verde seco y arcilla",           (110, 0.009), [(.68, .050, 135), (.70, .065, 45), (.74, .045, 90)]),
}

PRESETS = {key: Seed(0.5, float(n[0]), n[1], [[*a, 1.0] for a in acc]) for key, (_, _, n, acc) in _RAW.items()}
LABELS = {key: (raw[0], raw[1]) for key, raw in _RAW.items()}
DEFAULT = "marfil"
