"""Esquema de color de KDE para Dolphin y el resto de aplicaciones Qt.

Dolphin se tiñe con lo que KDE ofrece oficialmente: un esquema de colores, el
tema de iconos, la tipografía y el estilo Breeze. No se parchea ni se fuerza
ninguna hoja de estilos, así que todo su comportamiento queda intacto.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from typing import Any

from .. import icons, paths
from ..color.oklch import LCH, lch_from_hex, to_hex
from . import ini

SCHEME = "Plisse"


def _rgb(value: str) -> str:
    value = value.lstrip("#")
    return ",".join(str(int(value[i:i + 2], 16)) for i in (0, 2, 4))


def _nudge(value: str, delta: float) -> str:
    c = lch_from_hex(value)
    return to_hex(LCH(c.l + delta, c.c, c.h))


def scheme(theme: dict[str, Any]) -> dict[str, dict[str, str]]:
    c, dark = theme["colors"], theme["mode"] == "dark"

    def group(bg: str, alt: str, fg: str = c["ink"], dim: str = c["ink3"], **over: str) -> dict[str, str]:
        values = {
            "BackgroundNormal": bg, "BackgroundAlternate": alt,
            "DecorationFocus": c["accent"], "DecorationHover": c["accent"],
            "ForegroundNormal": fg, "ForegroundInactive": dim, "ForegroundActive": c["accent"],
            "ForegroundLink": c["second"], "ForegroundVisited": c["ink2"],
            "ForegroundNegative": c["bad"], "ForegroundNeutral": c["warn"], "ForegroundPositive": c["good"], **over}
        return {k: _rgb(v) for k, v in values.items()}

    on = c["onBloom"]
    return {
        "[ColorEffects:Disabled]": {"Color": _rgb(c["paper"]), "ColorAmount": "0", "ColorEffect": "0", "ContrastAmount": "0.6",
                                    "ContrastEffect": "1", "IntensityAmount": "0.05", "IntensityEffect": "2"},
        "[ColorEffects:Inactive]": {"Enable": "false"},
        "[Colors:View]": group(c["paper"], _nudge(c["paper"], .012 if dark else -.012)),
        "[Colors:Window]": group(c["ground"], c["sunken"]),
        "[Colors:Button]": group(c["raised"], c["veil"]),
        "[Colors:Header]": group(c["ground"], c["ground"]),
        "[Colors:Header][Inactive]": group(c["ground"], c["ground"], fg=c["ink2"]),
        "[Colors:Tooltip]": group(c["raised"], c["paper"]),
        "[Colors:Complementary]": group(c["ground"], c["sunken"]),
        "[Colors:Selection]": group(c["bloom"], c["veil"], fg=on, dim=on, ForegroundActive=on, ForegroundLink=on,
                                    ForegroundVisited=on, ForegroundNegative=on, ForegroundNeutral=on, ForegroundPositive=on),
        "[WM]": {k: _rgb(v) for k, v in {"activeBackground": c["ground"], "activeForeground": c["ink"], "activeBlend": c["ink"],
                                         "inactiveBackground": c["ground"], "inactiveForeground": c["ink3"], "inactiveBlend": c["ink3"]}.items()},
    }


def _globals(theme: dict[str, Any], cfg: dict[str, Any], iconset: str) -> ini.Groups:
    ui, mono = "Hanken Grotesk", "DM Mono"
    motion = {"full": "1", "calm": "0.6", "none": "0"}[cfg["appearance"]["motion"]]

    def font(family: str, size: float) -> str:
        return f"{family},{size:g},-1,5,400,0,0,0,0,0,0,0,0,0,0,1"

    return {
        "[General]": {"ColorScheme": SCHEME, "font": font(ui, 10.5), "menuFont": font(ui, 10.5), "toolBarFont": font(ui, 10),
                      "smallestReadableFont": font(ui, 9), "fixed": font(mono, 10.5), "AccentColor": _rgb(theme["colors"]["accent"])},
        "[Icons]": {"Theme": iconset},
        "[Sounds]": {"Theme": "Plisse"},
        "[KDE]": {"widgetStyle": "Breeze", "AnimationDurationFactor": motion},
        **scheme(theme),
    }


def _twin(color: str, now: str | None, flip: bool) -> str:
    """Dolphin guarda en caché los iconos de la lista y solo la vacía si cambia la paleta. Al cambiar solo
    de iconos, el fondo de los rótulos se mueve 1/255: no se ve, pero basta para que se repinte."""
    red, green, blue = color.split(",")
    twin = f"{red},{green},{int(blue) ^ 1}"
    if flip:
        return twin if now == color else color
    return twin if now == twin else color


def _memory():
    """Valores que había antes de Plissé, para poder devolverlos al desinstalar."""
    return paths.state() / "kde-before.json"


def apply(theme: dict[str, Any], cfg: dict[str, Any]) -> str:
    title = {"[General]": {"ColorScheme": SCHEME, "Name": "Plissé", "shadeSortColumn": "true"}, "[KDE]": {"contrast": "4"}}
    paths.write(paths.data_home() / "color-schemes" / f"{SCHEME}.colors", ini.merge("", {**scheme(theme), **title}))
    target = paths.config_home() / "kdeglobals"
    text = target.read_text(encoding="utf-8") if target.exists() else ""
    now = ini.read(text, {"[Icons]": {"Theme": ""}, "[Colors:Tooltip]": {"BackgroundNormal": ""}})
    worn, tip = now["[Icons]"]["Theme"] or "", now["[Colors:Tooltip]"]["BackgroundNormal"]
    iconset = icons.active(cfg, theme["mode"], worn)
    changes = _globals(theme, cfg, iconset)
    changes["[Colors:Tooltip]"]["BackgroundNormal"] = _twin(changes["[Colors:Tooltip]"]["BackgroundNormal"], tip, iconset != worn)
    # Lo que una versión anterior de Plissé no tocaba aún no está en la memoria: se apunta ahora, antes de cambiarlo.
    known = json.loads(_memory().read_text(encoding="utf-8")) if _memory().exists() else {}
    before = {group: {**keys, **known.get(group, {})} for group, keys in {**known, **ini.read(text, changes)}.items()}
    if before != known:
        paths.write(_memory(), json.dumps(before))
    if not cfg["sounds"]["programs"]:
        ours = ini.read(text, {"[Sounds]": {"Theme": None}})["[Sounds]"]["Theme"] == "Plisse"
        changes["[Sounds]"] = before["[Sounds]"] if ours else {}
    if not paths.write(target, ini.merge(text, changes)):
        return f"sin cambios; iconos {iconset}"
    _notify()
    return f"aplicado; las ventanas abiertas se repintan solas; iconos {iconset}"


def detach() -> None:
    """Devuelve kdeglobals a los valores previos a Plissé."""
    target = paths.config_home() / "kdeglobals"
    icons.detach()
    if not _memory().exists():
        return
    before = json.loads(_memory().read_text(encoding="utf-8"))
    if target.exists():
        text = ini.merge(target.read_text(encoding="utf-8"), before)
        if text.strip():
            paths.write(target, text)
        else:
            target.unlink()
    (paths.data_home() / "color-schemes" / f"{SCHEME}.colors").unlink(missing_ok=True)
    _memory().unlink()
    _notify()


def _notify() -> None:
    """Señales que escuchan las aplicaciones KDE para releer paleta, fuentes e iconos."""
    if not shutil.which("dbus-send"):
        return
    # El orden importa. El primer aviso de iconos da a Qt el nombre del tema; con el segundo, KDE lo carga;
    # y la paleta, al final, hace que todo se repinte con los iconos ya cambiados.
    for args in (["/KIconLoader", "org.kde.KIconLoader.iconChanged", "int32:0"],
                 ["/KIconLoader", "org.kde.KIconLoader.iconChanged", "int32:0"],
                 ["/KGlobalSettings", "org.kde.KGlobalSettings.notifyChange", "int32:0", "int32:0"],
                 ["/KGlobalSettings", "org.kde.KGlobalSettings.notifyChange", "int32:1", "int32:0"]):
        subprocess.run(["dbus-send", "--session", "--type=signal", *args], check=False, timeout=3,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
