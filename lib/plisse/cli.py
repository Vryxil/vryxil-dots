"""Orden `plisse`: todo lo que hace la interfaz también se puede hacer desde la terminal."""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
from importlib import import_module
from pathlib import Path
from typing import Any

from . import NAME, SECTIONS, SURFACES, VERSION


class _Later:
    """Un módulo que se carga al usarlo: cada orden solo espera por las piezas que necesita."""

    def __init__(self, name: str) -> None:
        self._name = name

    def __getattr__(self, what: str) -> Any:
        return getattr(import_module(f".{self._name}", __package__), what)


display, hypr, icons, library, paths, settings, shell, theme = map(
    _Later, ("display", "hypr", "icons", "library", "paths", "settings", "shell", "theme"))


def _out(data: Any) -> None:
    print(json.dumps(data, ensure_ascii=False))


def _set_wallpaper(path: Path) -> None:
    library.select(path)
    theme.apply()


def wallpaper(a: argparse.Namespace) -> int:
    if a.what == "current":
        _out(library.current()) if a.json else print(library.current().get("path", ""))
        return 0
    if a.what == "restore":         # al iniciar sesión
        path = library.current().get("path", "")
        if settings.get("wallpapers.onLogin") == "random" or not Path(path).is_file():
            path = str(library.step("random"))
        _set_wallpaper(Path(path))
        return 0
    if a.what == "set":
        if not a.path:
            raise ValueError("Indica una imagen: plisse wallpaper set ~/foto.jpg")
        _set_wallpaper(paths.expand(a.path))
    else:
        _set_wallpaper(library.step(a.what))
    print(library.current()["name"])
    return 0


def lib(a: argparse.Namespace) -> int:
    index = library.scan(force=a.force)
    if a.json:
        _out(index)
        return 0
    print(f"{len(index['items'])} fondos, {index['fresh']} nuevos")
    for row in index["rejected"]:
        print(f"  omitido  {row['path']}: {row['reason']}")
    return 0


def themes(a: argparse.Namespace) -> int:
    if a.what == "show":
        _out(theme.describe())
        return 0
    if a.what == "toggle":
        settings.put("appearance.mode", "light" if theme.describe()["mode"] == "dark" else "dark")
    elif a.what in ("dark", "light", "auto"):
        settings.put("appearance.mode", "wallpaper" if a.what == "auto" else a.what)
    elif a.what == "preset":
        if a.value:
            settings.put("appearance.preset", a.value)
        settings.put("appearance.source", "preset")
    elif a.what == "wallpaper":
        settings.put("appearance.source", "wallpaper")
    result = theme.apply()
    if a.json:
        _out(result)
    else:
        for name, row in result["report"].items():
            print(f"{'✓' if row['ok'] else '✗'} {name}: {row['detail']}")
    return 0 if all(r["ok"] for r in result["report"].values()) else 1


def displays(a: argparse.Namespace) -> int:
    if a.what == "list":
        _out({"monitors": display.layout(), "trial": display.trial()})
    elif a.what == "try":
        _out(display.attempt(display.parse(sys.stdin.read() if a.value in (None, "-") else a.value)))
    elif a.what == "confirm":
        display.confirm()
    elif a.what == "revert":
        display.revert()
    elif a.what == "guard":
        display.guard(int(a.value))
    elif a.what == "range":
        display.range_at_login()
    return 0


def clip(a: argparse.Namespace) -> int:
    from . import clipboard

    return clipboard.run(a.what, a.value or "")


def shells(a: argparse.Namespace) -> int:
    if a.what in ("stop", "restart"):
        shell.stop()
    if a.what in ("start", "restart"):
        shell.start()
    if a.what == "status":
        print("en marcha" if shell.running() else "detenida")
    return 0


def openit(a: argparse.Namespace) -> int:
    if a.section and a.what != "settings":
        raise ValueError("Solo los ajustes tienen secciones")
    if a.section:
        shell.call("ui", "settings", a.section)
    else:
        shell.call(a.what, "toggle")
    return 0


def iconset(a: argparse.Namespace) -> int:
    if a.what == "set":
        found = icons.family(a.value or "")
        if not found:
            raise ValueError(f"no hay ningún tema de iconos «{a.value or ''}» (plisse icons list)")
        settings.put("appearance.icons", found.id)
        theme.apply()
        return 0
    book = icons.catalogue(settings.load(), theme.describe())
    if a.json:
        _out(book)
        return 0
    for row in book["items"]:
        print(f"{'●' if row['id'] == book['current'] else ' '} {row['id']}" + (f"  (ahora {row['variant']})" if row["variant"] != row["id"] else ""))
    return 0


def programs(a: argparse.Namespace) -> int:
    from . import apps

    if a.what == "run":
        if not a.value:
            raise ValueError("falta el programa: plisse apps run -- htop")
        command = apps.in_terminal(a.value)
        os.execvp(command[0], command)
    if a.what == "reveal":
        if len(a.value) != 1:
            raise ValueError("falta el archivo que se quiere mostrar")
        command = apps.reveal(os.path.abspath(a.value[0]))
        os.execvp(command[0], command)
    if a.what == "set":
        if len(a.value) != 2:
            raise ValueError("uso: plisse apps set browser firefox")
        app = apps.choose(*a.value)
        if not a.json:
            print(f"{apps.ROLES[a.value[0]].name}: {app.name}")
            return 0
    book = apps.catalogue()
    if a.json:
        _out(book)
        return 0
    for row in book:
        names = {i["id"]: i["name"] for i in row["items"]}
        print(f"{row['id']:<10} {names.get(row['current'], 'sin elegir')}")
        for app_id, name in names.items():
            print(f"           {'●' if app_id == row['current'] else ' '} {app_id.removesuffix('.desktop')}  ({name})")
    return 0


def connectivity(a: argparse.Namespace) -> int:
    from . import link

    def on(value: str | None) -> bool:
        if value not in ("on", "off"):
            raise ValueError(f"uso: plisse link {a.what} on|off")
        return value == "on"

    value = a.value[0] if a.value else None
    if a.what == "status":
        _out(link.status())
    elif a.what == "bluetooth":
        link.bluetooth(on(value))
    elif a.what == "airplane":
        link.airplane(on(value))
    elif a.what == "agent":
        try:
            from . import pairing
        except ImportError:
            raise RuntimeError("Falta python-gobject para emparejar con código: sudo pacman -S python-gobject") from None
        pairing.run()
    elif value is None:
        raise ValueError(f"falta un valor para «{a.what}»")
    elif a.what == "details":
        _out(link.details(value))
    elif a.what == "hidden":
        # La contraseña llega por la entrada para que no quede a la vista en la lista de procesos.
        link.hidden(value, sys.stdin.readline().rstrip("\n") if not sys.stdin.isatty() else __import__("getpass").getpass("Contraseña (vacía si es abierta): "))
    elif a.what == "forget":
        link.forget(value)
    else:
        link.tunnel(value, on(a.value[1] if len(a.value) > 1 else None))
    return 0


def audio(a: argparse.Namespace) -> int:
    from . import sound

    def need(n: int, usage: str) -> list[str]:
        if len(a.value) < n:
            raise ValueError(f"uso: plisse sound {usage}")
        return a.value

    if a.what == "watch":
        sound.watch()
    elif a.what == "mode":
        card, index = need(2, "mode <tarjeta> <modo>")[:2]
        sound.mode(int(card), int(index))
    elif a.what == "port":
        node, index = need(2, "port <dispositivo> <conector>")[:2]
        sound.port(int(node), int(index))
    elif a.what == "move":
        stream, target = need(2, "move <aplicación> <salida|auto>")[:2]
        sound.move(int(stream), target)
    elif a.what == "test":
        sound.test(*need(1, "test left|right|both [salida]")[:2])
    elif a.what == "echo":
        sound.echo(*a.value[:1])
    else:
        now = sound.status()
        if a.json:
            _out(now)
            return 0
        for card in now["cards"]:
            print(f"{card['id']:>4}  {card['name']}")
            for m in card["modes"]:
                print(f"      {'●' if m['index'] == card['mode'] else ' '} {m['index']}  {m['name']}")
            for node, info in now["nodes"].items():
                if info.get("card") == card["id"]:
                    print(f"      dispositivo {node}: " + " · ".join(("● " if q["index"] == info["port"] else "") + f"{q['name']} ({q['index']})" + ("" if q["plugged"] else ", sin enchufar") for q in info["ports"]))
    return 0


def performance(a: argparse.Namespace) -> int:
    from . import perf

    if a.what == "watch":
        perf.watch()
        return 0
    now = perf.once()
    if a.json:
        _out(now)
        return 0
    cpu, size = now["cpu"], lambda b: f"{b / 1073741824:.1f} GB"
    print(f"{cpu['name']} · {cpu['cores']} núcleos" + (f" · {cpu['temperature']}°" if cpu["temperature"] is not None else "") + (f" · {cpu['frequency'] / 1000:.1f} GHz" if cpu["frequency"] else ""))
    for g in now["graphics"]:
        print(g["name"] + (" · dormida" if g["asleep"] else f" · {g['use']:.0f} %" if g["use"] is not None else " · sin lectura de uso"))
    for place in now["places"]:
        print(f"{place['path']}: {size(place['used'])} de {size(place['total'])}")
    print("Más procesador: " + ", ".join(f"{p['name']} {p['value']:.1f} %" for p in now["programs"]["cpu"]))
    print("Más memoria: " + ", ".join(f"{p['name']} {size(p['value'])}" for p in now["programs"]["memory"]))
    return 0


def powering(a: argparse.Namespace) -> int:
    from . import energy

    if a.what != "status":
        print(energy.NAMES[energy.choose(a.what)])
        return 0
    now = energy.status()
    if a.json:
        _out(now)
        return 0
    if not now["ready"]:
        raise RuntimeError(energy.excuse(now))
    for kind in now["profiles"]:
        print(f"{'●' if kind == now['profile'] else ' '} {kind:<12} {energy.NAMES[kind]}")
    print("Lo lleva " + now["service"] + (f" ({now['driver']})" if now["driver"] else ""))
    if now["held"]:
        print("Lo mantiene " + ", ".join(now["held"]))
    if now["slowed"]:
        print("Frenado: " + energy.REASONS.get(now["slowed"], now["slowed"]))
    return 0


def media(a: argparse.Namespace) -> int:
    if a.what == "status":
        now = json.loads(shell.call("media", "status"))
        if a.json:
            _out(now)
        elif now:
            print(("▶ " if now["playing"] else "⏸ ") + " · ".join(filter(None, (now["title"], now["artist"], now["source"]))))
        else:
            print("Nada sonando")
        return 0
    if a.what == "sources":
        book = json.loads(shell.call("media", "sources"))
        if a.json:
            _out(book)
            return 0
        print(("●" if book["automatic"] else " ") + " auto  (sigue a lo que suene)")
        for p in book["items"]:
            print(("●" if p["current"] and not book["automatic"] else " ") + f" {p['name']}" + ("  ▶" if p["playing"] else ""))
        return 0
    if a.what == "source":
        if not a.value:
            raise ValueError("uso: plisse media source auto|NOMBRE")
        message = shell.call("media", "source", a.value)
        if message:
            raise ValueError(message)
        return 0
    message = shell.call("media", "run", a.what)
    if message:
        print(message)
    return 0


def brightness(a: argparse.Namespace) -> int:
    script = Path(__file__).with_name("brightness.sh")
    os.execvp("sh", ["sh", str(script), a.what])


def shoot(a: argparse.Namespace) -> int:
    from . import capture

    return capture.main([a.what])


def lock(_: argparse.Namespace) -> int:
    conf = paths.config_home() / "hypr" / "plisse" / "hyprlock.conf"
    if subprocess.run(["pgrep", "-x", "-u", str(os.getuid()), "hyprlock"], stdout=subprocess.DEVNULL, check=False).returncode == 0:
        return 0
    # hyprlock conserva este número de proceso: con él, la interfaz sabe cuándo se desbloquea y retiene los avisos hasta
    # entonces. Se le cuenta sin esperarla, para no retrasar el bloqueo ni depender de que esté en marcha.
    shell.tell("lock", "watch", str(os.getpid()))
    os.execvp("hyprlock", ["hyprlock", "-c", str(conf)])


def config(a: argparse.Namespace) -> int:
    if a.key is None:
        print(json.dumps(settings.load(), ensure_ascii=False, indent=2))
    elif a.value is None:
        _out(settings.get(a.key))
    else:
        try:
            value = json.loads(a.value)
        except ValueError:
            value = a.value
        settings.put(a.key, value)
        if a.key.startswith("appearance.") or a.key == "sounds.programs":
            theme.apply()
        elif a.key.startswith("touchpad."):
            from . import touchpad

            touchpad.apply()
    return 0


def pad(a: argparse.Namespace) -> int:
    from . import touchpad

    if a.what == "status":
        now = touchpad.status()
        if a.json:
            _out(now)
            return 0
        print("Desplazarse con " + ("el borde" if now["scroll"] == "edge" else "dos dedos"))
        print("Desplazamiento natural: " + ("sí" if now["natural"] else "no"))
        for name in now["pinned"]:
            print(f"Tu user.lua fija «{touchpad.OPTIONS[name]}», y manda sobre esto.")
        if not now["present"]:
            print("No aparece ningún touchpad.")
        return 0
    allowed = {"scroll": {"fingers": "fingers", "edge": "edge"}, "natural": {"on": True, "off": False}}[a.what]
    if a.value not in allowed:
        raise ValueError(f"Uso: plisse touchpad {a.what} " + "|".join(allowed))
    touchpad.choose(a.what, allowed[a.value])
    return 0


def session(_: argparse.Namespace) -> int:
    """Arranque de la sesión. La interfaz va primero: ya tiene la paleta y el fondo de la última vez."""
    if not settings.file().exists():
        settings.save(settings.load())

    def restore() -> None:
        try:
            wallpaper(argparse.Namespace(what="restore"))
        except Exception:
            theme.apply()           # sin fondo utilizable, al menos los colores
            raise

    from . import apps, touchpad

    steps = [shell.start, library.scan, restore, apps.sync, touchpad.apply]
    if not theme.palette_file().exists():
        steps = [library.scan, restore, shell.start, apps.sync, touchpad.apply]
    failed = 0
    for step in steps:
        try:
            step()
        except Exception as error:  # noqa: BLE001 - la sesión debe arrancar aunque falle un paso
            failed = 1
            print(f"plisse: {error}", file=sys.stderr)
    return failed


def doctor(_: argparse.Namespace) -> int:
    from . import doctor as doc

    checks = doc.run()
    colour = sys.stdout.isatty()
    for c in checks:
        mark = ("\033[32m✓\033[0m" if c.ok else "\033[31m✗\033[0m") if colour else ("✓" if c.ok else "✗")
        print(f"{mark} {c.title:<46} {c.detail}")
        if c.fix:
            print(f"  → {c.fix}")
    bad = sum(not c.ok for c in checks)
    print("\nTodo en orden." if not bad else f"\n{bad} asunto(s) por revisar.")
    return 1 if bad else 0


def about(_: argparse.Namespace) -> int:
    from . import about as card

    _out(card.info())
    return 0


def uninstall(a: argparse.Namespace) -> int:
    script = paths.data() / "installer" / "uninstall.sh"
    if not script.exists():
        raise RuntimeError("No encuentro el desinstalador; ejecútalo desde el repositorio: ./uninstall.sh")
    os.execvp("bash", ["bash", str(script), *a.rest])


class _Skipped:
    def add_argument(self, *_: Any, **__: Any) -> None:
        pass


def parser(only: str = "") -> argparse.ArgumentParser:
    """El intérprete completo o, si se sabe qué orden es, solo su parte: es lo más lento de arrancar."""
    p = argparse.ArgumentParser(prog="plisse", description=f"{NAME} {VERSION}: control del escritorio")
    p.add_argument("--version", action="version", version=f"{NAME} {VERSION}")
    sub = p.add_subparsers(dest="cmd", required=True, metavar="orden")

    def cmd(name, func, text, **kw):
        if only and name != only:
            return _Skipped()
        s = sub.add_parser(name, help=text, description=text, **kw)
        s.set_defaults(func=func)
        return s

    s = cmd("wallpaper", wallpaper, "cambia el fondo de pantalla")
    s.add_argument("what", choices=["set", "next", "prev", "random", "current", "restore"])
    s.add_argument("path", nargs="?")
    s.add_argument("--json", action="store_true")
    s = cmd("library", lib, "actualiza la biblioteca de fondos")
    s.add_argument("--json", action="store_true")
    s.add_argument("--force", action="store_true", help="vuelve a analizar todas las imágenes")
    s = cmd("theme", themes, "modo claro/oscuro y origen del color")
    s.add_argument("what", choices=["apply", "show", "toggle", "dark", "light", "auto", "preset", "wallpaper"])
    s.add_argument("value", nargs="?")
    s.add_argument("--json", action="store_true")
    s = cmd("icons", iconset, "temas de iconos instalados")
    s.add_argument("what", choices=["list", "set"])
    s.add_argument("value", nargs="?")
    s.add_argument("--json", action="store_true")
    s = cmd("apps", programs, "aplicaciones predeterminadas")
    s.add_argument("what", choices=["list", "set", "run", "reveal"], help="run abre un programa en la terminal elegida; reveal enseña un archivo en su carpeta")
    s.add_argument("value", nargs="*")
    s.add_argument("--json", action="store_true")
    s = cmd("link", connectivity, "red, Bluetooth y modo avión")
    s.add_argument("what", choices=["status", "bluetooth", "airplane", "details", "hidden", "forget", "vpn", "agent"], help="bluetooth on|off · airplane on|off · details INTERFAZ · hidden NOMBRE · forget UUID · vpn UUID on|off")
    s.add_argument("value", nargs="*")
    s = cmd("sound", audio, "salidas, micrófonos y a dónde va cada aplicación")
    s.add_argument("what", nargs="?", default="status", choices=["status", "watch", "mode", "port", "move", "test", "echo"],
                   help="mode TARJETA MODO · port DISPOSITIVO CONECTOR · move APLICACIÓN SALIDA|auto · test left|right|both [SALIDA] · echo [MICRÓFONO]")
    s.add_argument("value", nargs="*")
    s.add_argument("--json", action="store_true")
    s = cmd("perf", performance, "uso del equipo: procesador, memoria, gráfica y discos")
    s.add_argument("what", nargs="?", default="status", choices=["status", "watch"])
    s.add_argument("--json", action="store_true")
    s = cmd("energy", powering, "perfil de energía: ahorro, equilibrado o rendimiento")
    s.add_argument("what", nargs="?", default="status", choices=["status", "saver", "balanced", "performance", "next"])
    s.add_argument("--json", action="store_true", help="solo para status")
    s = cmd("touchpad", pad, "desplazamiento del touchpad: dos dedos o el borde, natural o no")
    s.add_argument("what", nargs="?", default="status", choices=["status", "scroll", "natural"], help="scroll fingers|edge · natural on|off")
    s.add_argument("value", nargs="?")
    s.add_argument("--json", action="store_true", help="solo para status")
    s = cmd("display", displays, "pantallas, con reversión automática")
    s.add_argument("what", choices=["list", "try", "confirm", "revert", "guard", "range"])
    s.add_argument("value", nargs="?")
    s = cmd("clip", clip, "historial del portapapeles")
    s.add_argument("what", choices=["watch", "store", "list", "show", "copy", "paste", "delete", "wipe", "pause", "persist"])
    s.add_argument("value", nargs="?")
    s = cmd("open", openit, "abre o cierra una pantalla de la interfaz")
    s.add_argument("what", choices=SURFACES)
    s.add_argument("section", nargs="?", choices=SECTIONS, help="sección, solo para settings")
    s = cmd("media", media, "maneja lo que esté sonando en cualquier aplicación")
    s.add_argument("what", choices=["toggle", "next", "previous", "stop", "status", "sources", "source"], help="source auto|NOMBRE elige con qué aplicación se trabaja")
    s.add_argument("value", nargs="?")
    s.add_argument("--json", action="store_true", help="solo para status y sources")
    # La orden real es brightness.sh, a la que `bin/plisse` llama sin pasar por aquí.
    s = cmd("brightness", brightness, "brillo de la pantalla integrada, sin llegar a apagarla")
    s.add_argument("what", choices=["up", "down", "dim", "restore"])
    s = cmd("capture", shoot, "captura la pantalla, la ventana activa o una zona")
    s.add_argument("what", choices=["screen", "window", "area"])
    s = cmd("shell", shells, "proceso de la interfaz")
    s.add_argument("what", choices=["start", "stop", "restart", "status"])
    s = cmd("config", config, "lee o cambia un ajuste")
    s.add_argument("key", nargs="?")
    s.add_argument("value", nargs="?")
    cmd("lock", lock, "bloquea la sesión")
    cmd("session", session, "prepara la sesión (lo llama Hyprland al iniciar)")
    cmd("doctor", doctor, "revisa la instalación")
    cmd("about", about, "versión y ficha del equipo (JSON)")
    cmd("uninstall", uninstall, "desinstala Plissé y restaura las copias", add_help=False)
    return p


COMMANDS = ("wallpaper", "library", "theme", "icons", "apps", "link", "sound", "perf", "energy", "touchpad", "display", "clip", "open", "media",
            "brightness", "capture", "shell", "config", "lock", "session", "doctor", "about", "uninstall")


def main(argv: list[str] | None = None) -> int:
    argv = sys.argv[1:] if argv is None else argv
    known = argv and argv[0] in COMMANDS
    args, rest = parser(argv[0] if known else "").parse_known_args(argv)
    args.rest = rest
    if rest and args.cmd != "uninstall":        # el desinstalador interpreta sus propias opciones
        parser().error("no se reconoce: " + " ".join(rest))
    try:
        return args.func(args) or 0
    except (ValueError, KeyError, RuntimeError, hypr.HyprError, OSError, subprocess.SubprocessError) as error:
        print(f"plisse: {error.args[0] if isinstance(error, KeyError) else error}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        return 130
