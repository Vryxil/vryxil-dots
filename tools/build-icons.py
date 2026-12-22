#!/usr/bin/env python3
"""Genera el tema de iconos Plissé (carpetas y lugares) en share/icons/Plisse.

Los SVG llevan las clases de color de KDE, así que Dolphin los tiñe con el
acento activo sin regenerar nada. Todo lo demás se hereda de Breeze.
"""

from __future__ import annotations

import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "share" / "icons" / "Plisse"
STYLE = ('<style type="text/css" id="current-color-scheme">'
         ".ColorScheme-Text{color:#4a4340;}.ColorScheme-Accent{color:#c98a94;}.ColorScheme-Background{color:#faf5f1;}</style>")

# Los dibujos salen de la misma fuente que los iconos de la interfaz.
GLYPHS = dict(re.findall(r'"([\w-]+)": "(M[^"]+)"', (ROOT / "shell/design/Glyph.qml").read_text(encoding="utf-8")))
GLYPHS |= {
    "home": "M4.500 20.500v-9.500a7.500 7.500 0 0 1 15 0v9.500z M9.500 20.500v-5a2.500 2.500 0 0 1 5 0v5",
    "download": "M12 4v11 M7.500 11l4.500 4.500 4.500-4.500 M5 20h14",
    "document": "M6 3.500h8.500l4 4v13H6z M9.500 11h5.500 M9.500 14.500h5.500",
    "video": "M4 6.500h11v11H4z M15 10.500l5-3v9l-5-3",
    "users": "M5 20v-2.500a4.500 4.500 0 0 1 9 0V20 M6.800 8.500a2.700 2.700 0 1 0 5.400 0a2.700 2.700 0 1 0-5.400 0 M15.500 13.300a4.200 4.200 0 0 1 4 4.200V20 M15 6a2.600 2.600 0 0 1 0 5",
    "template": "M4.500 4.500h15v15h-15z M4.500 9.500h15 M10 9.500v10",
    "clock": "M3.500 12a8.500 8.500 0 1 0 17 0a8.500 8.500 0 1 0-17 0 M12 7v5l3.500 2",
    "drive": "M4 14.500l2.500-8.500h11l2.500 8.500v4H4z M4 14.500h16 M16.500 16.600v.1",
    "usb": "M8 10.500V4.500h8v6 M6 10.500h12v7a3 3 0 0 1-3 3H9a3 3 0 0 1-3-3z M10.500 7v.8 M13.500 7v.8",
    "network": "M9 4h6v5H9z M4 15h6v5H4z M14 15h6v5h-6z M12 9v3 M7 15v-3h10v3",
    "git": "M7 5v14 M7 14c0-3 10-1.500 10-6 M5 5a2 2 0 1 0 4 0a2 2 0 1 0-4 0 M5 19a2 2 0 1 0 4 0a2 2 0 1 0-4 0 M15 7a2 2 0 1 0 4 0a2 2 0 1 0-4 0",
    "game": "M7.500 8.500h9a5 5 0 0 1 4.500 6c-.6 2.800-3 3-4.500 1.500H7.500C6 17.500 3.600 17.300 3 14.500a5 5 0 0 1 4.500-6z M8 11v3 M6.500 12.500h3 M16 12.500v.1",
}

PLACES = {
    "folder": None, "folder-open": None, "inode-directory": None,
    "user-home": "home", "folder-home": "home", "user-desktop": "display", "folder-desktop": "display",
    "folder-documents": "document", "folder-text": "document", "folder-download": "download", "folder-downloads": "download",
    "folder-music": "music", "folder-sound": "music", "folder-pictures": "image", "folder-image": "image", "folder-images": "image",
    "folder-videos": "video", "folder-video": "video", "folder-publicshare": "users", "folder-public": "users",
    "folder-templates": "template", "folder-favorites": "heart", "folder-bookmark": "heart", "folder-recent": "clock",
    "folder-network": "network", "folder-remote": "network", "folder-development": "code", "folder-script": "code",
    "folder-git": "git", "folder-games": "game", "folder-locked": "lock", "folder-cloud": "external", "folder-temp": "clock",
}
# En el panel lateral, trazo fino del color del texto.
SYMBOLIC = {
    **{name: glyph or "folder" for name, glyph in PLACES.items() if name != "inode-directory"},
    "user-trash": "trash", "user-trash-full": "trash", "trash-empty": "trash", "document-open-recent": "clock", "view-calendar-day": "clock",
    "drive-harddisk": "drive", "drive-harddisk-root": "drive", "drive-harddisk-symbolic": "drive", "drive-removable-media": "usb",
    "drive-removable-media-usb": "usb", "media-flash-sd-mmc": "usb", "network-workgroup": "network", "network-server": "network",
    "computer": "display", "folder-saved-search": "search", "folder-search": "search", "tag": "heart",
}


def stroke(path: str, size: float, x: float, y: float, width: float, cls: str, opacity: float = 1) -> str:
    k = size / 24
    return (f'<g transform="translate({x:g} {y:g}) scale({k:.4f})" class="{cls}" style="fill:none;stroke:currentColor;stroke-opacity:{opacity:g};'
            f'stroke-width:{width / k:.3f};stroke-linecap:round;stroke-linejoin:round"><path d="{path}"/></g>')


def folder(glyph: str | None, opened: bool = False) -> str:
    """Carpeta de papel: contraportada, una hoja y la tapa plisada con su esquina de pétalo."""
    back = '<path class="ColorScheme-Accent" style="fill:currentColor" d="M6 15a4 4 0 0 1 4-4h13c5.500 0 5.500 6 11 6h20a4 4 0 0 1 4 4v28H6z"/>'
    shade = '<path style="fill:#1a0f10;fill-opacity:.12" d="M6 15a4 4 0 0 1 4-4h13c5.500 0 5.500 6 11 6h20a4 4 0 0 1 4 4v28H6z"/>'
    sheet = f'<path style="fill:#fffaf5;fill-opacity:.9" d="M10 {17 if opened else 20.5}a2 2 0 0 1 2-2h40a2 2 0 0 1 2 2V44H10z"/>'
    top = 29 if opened else 24
    cover = f"M6 {top + 3}a3 3 0 0 1 3-3h46a3 3 0 0 1 3 3v14a13 13 0 0 1-13 13H9a3 3 0 0 1-3-3z"
    # Pliegues alternos de luz y sombra. Los extremos siguen las esquinas: QtSvg no recorta con clipPath.
    pleats = ""
    for i in range(8):
        x = 6 + i * 6.5
        shape = {
            0: f"M6 {top + 3}a3 3 0 0 1 3-3h3.5V54H9a3 3 0 0 1-3-3z",
            6: f"M45 {top}h6.5V52.27A13 13 0 0 1 45 54z",
            7: f"M51.5 {top}H55a3 3 0 0 1 3 3V41a13 13 0 0 1-6.5 11.27z",
        }.get(i, f"M{x:g} {top}h6.5V54h-6.5z")
        tint, alpha = ("#fff", .10) if i % 2 == 0 else ("#1a0f10", .07)
        pleats += f'<path style="fill:{tint};fill-opacity:{alpha}" d="{shape}"/>'
    # KDE da como «Accent» el color de selección, que es suave. Una veladura con el color del
    # texto lo aclara en modo oscuro y lo oscurece en modo claro: siempre se separa del fondo.
    front = (f'<path class="ColorScheme-Accent" style="fill:currentColor" d="{cover}"/>'
             f'<path class="ColorScheme-Text" style="fill:currentColor;fill-opacity:.33" d="{cover}"/>{pleats}'
             f'<path style="fill:none;stroke:#fff;stroke-opacity:.35;stroke-width:1" d="M7 {top + 1}h50"/>')
    mark = stroke(GLYPHS[glyph], 19, 22.5, (top + 54) / 2 - 9.5, 2.2, "ColorScheme-Background", .95) if glyph else ""
    shadow = f'<path style="fill:#1a0f10;fill-opacity:.16" d="M6 {top - 2}h52v3H6z"/>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">{STYLE}{back}{shade}{sheet}{shadow}{front}{mark}</svg>\n'


def symbolic(glyph: str, size: int) -> str:
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" width="{size}" height="{size}">{STYLE}'
            f'{stroke(GLYPHS[glyph], size, 0, 0, 1.15 if size == 16 else 1.3, "ColorScheme-Text")}</svg>\n')


INDEX = """[Icon Theme]
Name=Plissé
Comment=Carpetas de papel plisado que toman el color de acento. Lo demás, de Breeze.
Inherits=breeze,hicolor
Example=folder
FollowsColorScheme=true
Directories=places/16,places/22,places/scalable

[places/16]
Size=16
Context=Places
Type=Fixed

[places/22]
Size=22
Context=Places
Type=Threshold
Threshold=3

[places/scalable]
Size=64
MinSize=28
MaxSize=512
Context=Places
Type=Scalable
"""


def main() -> None:
    if OUT.exists():
        shutil.rmtree(OUT)
    for sub in ("places/16", "places/22", "places/scalable"):
        (OUT / sub).mkdir(parents=True)
    (OUT / "index.theme").write_text(INDEX, encoding="utf-8")
    for name, glyph in PLACES.items():
        (OUT / "places/scalable" / f"{name}.svg").write_text(folder(glyph, name == "folder-open"), encoding="utf-8")
    for name, glyph in SYMBOLIC.items():
        for size in (16, 22):
            (OUT / f"places/{size}" / f"{name}.svg").write_text(symbolic(glyph, size), encoding="utf-8")
    print(f"{sum(1 for _ in OUT.rglob('*.svg'))} iconos en {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
