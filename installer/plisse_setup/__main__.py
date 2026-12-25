"""Flujo del instalador y del desinstalador."""

from __future__ import annotations

import argparse
import fcntl
import os
import shutil
import subprocess
import sys
from pathlib import Path

from plisse import NAME, VERSION, apps, capture, library, paths, settings, shell, theme, touchpad
from plisse import doctor as health
from plisse.targets import gtk, kde

from . import files, greeter, layout, monitors, system, ui


# ---------------------------------------------------------------- instalación

def choose_keyboard(args: argparse.Namespace, fresh: bool) -> tuple[str, str]:
    if args.keyboard:
        code, _, variant = args.keyboard.partition(":")
        return code, variant
    code, variant, origin = system.keyboard(paths.config_home())
    if not fresh:
        return code, variant
    label = code + (f":{variant}" if variant else "")
    ui.good(f"Teclado {label}", f"según {origin}" if origin else "no se ha podido detectar")
    reply = ui.prompt("Distribución de teclado", label, assume=args.yes)
    code, _, variant = reply.partition(":")
    return code, variant


def describe(plan: files.Plan, need: list[str], extra: list[str], spare: list[str], door: greeter.Door, screens: bool) -> None:
    ui.section("Qué se va a hacer")
    if need:
        ui.item("Instalar un paquete de los repositorios oficiales" if len(need) == 1 else f"Instalar {len(need)} paquetes de los repositorios oficiales")
        ui.flow(need)
    if extra:
        ui.item("Ofrecer un paquete opcional" if len(extra) == 1 else f"Ofrecer {len(extra)} paquetes opcionales")
        ui.flow([f"{p} ({system.optional()[p]})" for p in extra])
    if not need and not extra:
        ui.item("Paquetes: no falta ninguno")
    if spare:
        ui.item("Ofrecer quitar " + ", ".join(spare), "lo instaló una versión anterior y ya no se usa")

    groups: dict[str, int] = {}
    for copy in plan.create:
        groups[copy.group] = groups.get(copy.group, 0) + 1
    if plan.create:
        ui.item(f"Crear {len(plan.create)} archivos")
        ui.flow([f"{name} ({count})" for name, count in groups.items()])
    if plan.update:
        ui.item(f"Actualizar {len(plan.update)} archivos de una instalación anterior")
    if plan.stale:
        ui.item(f"Retirar {len(plan.stale)} archivos que ya no usa esta versión")
    if plan.aside:
        ui.item(f"Apartar {len(plan.aside)} archivos que sobran de versiones anteriores", "están cambiados: se guarda una copia")
        for path in plan.aside[:8]:
            ui.quiet(paths.tilde(path))
    if plan.junk:
        ui.item(f"Borrar {len(plan.junk)} restos", "cachés de Python sin uso y archivos a medio escribir")
    for block in plan.edits:
        old = block.target.exists()
        ui.item(("Añadir dos líneas a " if old else "Crear ") + paths.tilde(block.target), "con copia previa" if old else "")
    if plan.replace:
        print()
        ui.warn("Este archivo es tuyo y se va a sustituir. Antes se guarda una copia:" if len(plan.replace) == 1
                else f"Estos {len(plan.replace)} archivos son tuyos y se van a sustituir. Antes se guarda una copia de cada uno:")
        for copy in plan.replace[:12]:
            ui.quiet(paths.tilde(copy.target))
        if len(plan.replace) > 12:
            ui.quiet(f"y {len(plan.replace) - 12} más")
        ui.quiet(f"Copias en {paths.tilde(paths.state() / 'backups')}")
    if plan.kept:
        ui.item("No tocar: " + ", ".join(paths.tilde(c.target) for c in plan.kept))

    if door.pending:
        ui.item("Preparar la pantalla de entrada (SDDM)", "pide permiso de administrador")
        ui.quiet(", ".join(door.todo) or "el tema ya está puesto")
        ui.quiet("Escribe en /usr/share/sddm/themes/plisse, /etc/sddm.conf.d/zz-plisse.conf y /var/lib/plisse.")
        if door.keyboard:
            ui.quiet(f"SDDM usaría el teclado «{door.has}» y el tuyo es «{door.keyboard}»: se ofrecerá igualarlos, con un archivo en /etc/X11/xorg.conf.d.")
        if door.other:
            ui.quiet(f"Ahora usas el tema «{door.other}». Vuelve al desinstalar.")
        if door.enable:
            ui.quiet("Este equipo no arranca con ninguna: se preguntará antes de activarla." if not door.manager
                     else f"Ahora arranca con {door.manager}: se cambia por SDDM porque lo has pedido con --sddm. Vuelve al desinstalar.")
    elif door.reason:
        ui.item("No tocar la pantalla de entrada", door.reason)

    if screens:
        ui.item("Permitir el brillo de monitores externos y el rango RGB", "pide permiso de administrador")
        ui.quiet("Escribe una regla de udev, la carga de i2c-dev, una orden en /usr/lib/plisse y su permiso de polkit. Con --no-monitor no se toca.")

    ui.item("Ajustar el tema de KDE y de GTK", "colores, iconos y tipografía en kdeglobals; modo claro u oscuro en gsettings")
    ui.item("Abrir las carpetas con Dolphin y las terminales de KDE con Kitty", "solo si no has elegido otras; en mimeapps.list y kdeglobals")
    ui.quiet("Los valores anteriores se guardan y vuelven al desinstalar.")
    if not layout.wallpapers_folder().is_dir():
        ui.item(f"Crear la carpeta {paths.tilde(layout.wallpapers_folder())}")
    old_conf = paths.config_home() / "hypr/hyprland.conf"
    if old_conf.exists():
        print()
        ui.warn("Tienes un hyprland.conf. No se modifica, pero Hyprland dará prioridad al nuevo hyprland.lua. Si desinstalas Plissé, volverá a usarse el tuyo.")


def install_packages(need: list[str], args: argparse.Namespace, vital: bool = True) -> list[str]:
    """Instala con el ayudante de AUR si lo hay o con pacman. Devuelve lo que sigue faltando."""
    if not need:
        return []
    tool = system.helper()
    base = [tool] if tool else ["sudo", "pacman"]
    sure = ["--noconfirm"] if args.yes else []
    ui.section("Paquetes")
    if tool:
        ui.quiet(f"Se usa {tool}, que ya tienes instalado.")
    command = [*base, "-S", "--needed", *sure, *need]
    ui.command(" ".join(command))
    print()
    subprocess.run(command, check=False)
    left = system.missing(need)
    if left:
        print()
        ui.warn("No se han podido instalar todos: " + ", ".join(left))
        if not vital:
            ui.quiet("Son opcionales: se puede seguir sin ellos. El motivo que da pacman está arriba.")
            return left
        ui.quiet("El motivo que da pacman está arriba. Si no encuentra algún archivo (error 404), la lista de paquetes está anticuada: Arch no admite actualizaciones parciales, así que hay que actualizar todo el sistema.")
        # Una actualización completa nunca se da por aceptada con --yes: afecta a mucho más que Plissé.
        if not args.yes and ui.ask("¿Actualizar el sistema e intentarlo de nuevo?"):
            subprocess.run([*base, "-Syu", "--needed", *need], check=False)
            left = system.missing(need)
    return left


def remove_packages(spare: list[str], record: dict, args: argparse.Namespace) -> None:
    """Los de versiones anteriores. Quitar un paquete lo decide su dueño: con --yes solo se dice cómo."""
    command = ["sudo", "pacman", "-Rs", *spare]
    if args.yes:
        ui.quiet("Ya no hace falta " + ", ".join(spare) + ". Para quitarlo:")
        ui.command(" ".join(command))
        return
    if ui.ask("¿Quitar " + ", ".join(spare) + "? Lo instaló una versión anterior de Plissé y ya no lo usa."):
        subprocess.run(command, check=False)
    # Quitado o no, deja de ser cosa de Plissé: no se vuelve a preguntar.
    record["packages"] = [p for p in record["packages"] if p not in spare]


def write_files(plan: files.Plan, record: dict) -> files.Session:
    job = files.Session(record)
    try:
        for folder in plan.folders:
            job.folder(folder)
        for copy in plan.create:
            job.write(copy)
        for copy in plan.update:
            job.write(copy)
        for copy in plan.replace:
            job.write(copy, foreign=True)
        for copy in plan.same:
            job.adopt(copy)
        for block in plan.edits:
            job.edit(block)
        for path in plan.stale:
            job.drop(path)
        for path in plan.aside:
            job.drop(path, keep=True)
        for path in plan.junk:
            path.unlink(missing_ok=True)
        for name in plan.gone:
            record["files"].pop(name)
        job.tidy(plan.code)
        job.commit(version=VERSION)
    except BaseException as error:
        count = job.rollback()
        ui.bad("No se pudo terminar de copiar", "" if isinstance(error, KeyboardInterrupt) else str(error))
        ui.quiet(f"Se han deshecho los {count} cambios de esta ejecución. Todo está como antes.")
        raise SystemExit(130 if isinstance(error, KeyboardInterrupt) else 1) from None
    return job


def entrance(door: greeter.Door, args: argparse.Namespace) -> None:
    """La pantalla de entrada. Si falla, se dice y lo demás sigue: ningún otro componente depende de ella."""
    if not door.wanted:
        return
    ui.section("Pantalla de entrada")
    enable = door.enable and (bool(door.manager) or ui.ask("¿Activar SDDM para que el equipo arranque en la pantalla de entrada?", assume=args.yes))
    # Con otro teclado, una contraseña con símbolos no entraría aunque se escribiera bien.
    keys = door.keyboard if door.keyboard and ui.ask(f"¿Usar también tu teclado, «{door.keyboard}», en la pantalla de entrada? Ahora sería «{door.has}».", assume=args.yes) else ""
    if not door.todo and not enable and not keys:
        ui.good("SDDM ya estaba al día")
    else:
        try:
            greeter.install(door.files, enable, keys)
            ui.good("Tema de SDDM instalado", "se verá la próxima vez que cierres la sesión o enciendas el equipo")
        except (OSError, RuntimeError) as error:
            ui.bad("No se ha podido preparar SDDM", str(error))
            ui.quiet("El resto de Plissé funciona igual. Para intentarlo de nuevo, vuelve a ejecutar el instalador.")
            return
    if door.enable and not enable:
        ui.quiet("Para activarlo más adelante: sudo systemctl enable sddm.service")
    if enable and system.run("systemctl", "get-default").strip() not in ("graphical.target", ""):
        ui.warn("El equipo arranca en modo consola, así que SDDM no se abrirá solo. Para cambiarlo:")
        ui.command("sudo systemctl set-default graphical.target")
    if door.keyboard and not keys:
        ui.warn(f"En la pantalla de entrada tu contraseña se escribirá con el teclado «{door.has}».")


def externals() -> None:
    """Permisos para monitores externos. Si falla, se dice y lo demás sigue."""
    ui.section("Monitores externos")
    try:
        monitors.install()
        ui.good("Brillo por el cable de vídeo y rango RGB permitidos")
    except (OSError, RuntimeError) as error:
        ui.bad("No se ha podido dar el permiso", str(error))
        ui.quiet("El resto de Plissé funciona igual. Para intentarlo de nuevo, vuelve a ejecutar el instalador.")


def finish(record: dict) -> None:
    """Deja el entorno listo: tipografías, biblioteca, primer fondo y tema."""
    ui.section("Preparación")

    def step(label: str, action) -> None:
        try:
            with ui.working(label):
                note = action() or ""
            ui.good(label, note)
        except Exception as error:  # noqa: BLE001 - un paso fallido se informa y no impide el resto
            ui.bad(label, str(error))

    def fonts() -> None:
        if shutil.which("fc-cache"):
            subprocess.run(["fc-cache", "-f", str(paths.data_home() / "fonts/plisse")], check=True, timeout=60)

    def wallpapers() -> str:
        index = library.scan()
        return f"{len(index['items'])} fondos"

    def first() -> str:
        if not library.current():
            chosen = paths.bundled_wallpapers() / "arcada.jpg"
            library.select(chosen if chosen.exists() else library.step("random"))
        return library.current()["name"]

    def colours() -> str:
        report = theme.apply()["report"]
        failed = [name for name, row in report.items() if not row["ok"]]
        if failed:
            raise RuntimeError("; ".join(f"{n}: {report[n]['detail']}" for n in failed))
        return ", ".join(report)

    def menus() -> None:
        if shutil.which("kbuildsycoca6"):
            subprocess.run(["kbuildsycoca6", "--noincremental"], env={**os.environ, "XDG_MENU_PREFIX": "arch-"}, check=False, timeout=60,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def pad() -> str:
        touchpad.apply()
        return "" if touchpad.present() else "no hay ninguno; queda listo por si lo conectas"

    step("Tipografías registradas", fonts)
    step("Biblioteca de fondos", wallpapers)
    step("Primer fondo", first)
    step("Tema aplicado", colours)
    step("Menú de aplicaciones para Dolphin", menus)
    step("Terminal y gestor de archivos", apps.sync)
    step("Touchpad", pad)


def install(args: argparse.Namespace) -> int:
    repo = Path(args.source).resolve()
    installed = system.hyprland()
    helper = system.helper()
    ui.header(f"{NAME} {VERSION}", ["Un escritorio de papel y tela plisada", "para Arch Linux y Hyprland"], animate=not args.yes)

    ui.section("Este equipo")
    ui.good(system.distro())
    if installed:
        ok = installed >= system.MIN_HYPRLAND
        (ui.good if ok else ui.bad)("Hyprland " + ".".join(map(str, installed)),
                                    *([] if ok else ["Plissé necesita la 0.55 o posterior, que usa configuración en Lua."]))
        if not ok:
            ui.text("Actualiza el sistema y vuelve a ejecutar el instalador:")
            ui.command("sudo pacman -Syu")
            return 1
    else:
        offer = system.hyprland_available()
        ui.item("Hyprland no está instalado", "se instalará " + ".".join(map(str, offer)) if offer else "se instalará")
        if offer and offer < system.MIN_HYPRLAND:
            ui.bad("La versión de tus repositorios es anterior a la 0.55", "Actualiza antes el sistema con: sudo pacman -Syu")
            return 1
    ui.good(f"{helper}, ayudante de AUR", "todo lo necesario está en los repositorios oficiales") if helper else ui.item("Sin yay ni paru", "no hacen falta: todo está en los repositorios oficiales")

    need = [] if args.no_packages else system.missing(system.REQUIRED)
    extra = [] if args.no_packages else system.missing(system.optional())
    record = files.load_record()
    fresh = not (paths.config_home() / "hypr/user.lua").exists()
    keyboard = choose_keyboard(args, fresh)
    # Anunciar un selector de archivos que no puede arrancar dejaría a las aplicaciones sin ninguno.
    chooser = "python-gobject" in need or system.chooser()
    plan = layout.build(repo, *keyboard, chooser=chooser).compare(record)
    door = greeter.plan(repo, wanted=args.sddm, packages=not args.no_packages, keyboard=keyboard)
    if door.wanted and not door.present:
        need = [*need, "sddm"]

    screens = args.monitor and monitors.pending()
    spare = [] if args.no_packages else system.retired(record["packages"], paths.config_home())
    describe(plan, need, extra, spare, door, screens)
    if args.dry_run:
        print()
        ui.text("Es una simulación: no se ha cambiado nada.")
        return 0
    if plan.idle and not need and not door.pending and not screens:
        print()
        ui.good("Los archivos ya estaban al día")
    elif not ui.ask("¿Seguimos?", assume=args.yes):
        ui.text("No se ha cambiado nada.")
        return 0

    try:
        left = install_packages(need, args)
        if extra and ui.ask("¿Instalar también los opcionales? " + ", ".join(extra), assume=args.yes):
            install_packages(extra, args, vital=False)
    finally:
        # Se apunta ya lo que haya entrado: si algo falla después, desinstalar también lo quita.
        if asked := [*need, *extra]:
            absent = system.missing(asked)
            files.note_packages(record, [p for p in asked if p not in absent])
    critical = {"hyprland", "quickshell", "python-pillow"} & set(left)
    if critical:
        ui.bad("Sin " + ", ".join(sorted(critical)) + " Plissé no puede funcionar", "No se ha copiado ninguna configuración. Resuelve los paquetes y vuelve a ejecutar el instalador.")
        return 1
    if spare:
        remove_packages(spare, record, args)

    ui.section("Archivos")
    if "python-gobject" in left:
        chooser, plan = False, layout.build(repo, *keyboard, chooser=False).compare(record)
    if not chooser:
        ui.quiet("Sin python-gobject, las aplicaciones eligen archivos con la ventana de GTK.")
    rung = any(c.group == layout.CHOOSER for c in [*plan.create, *plan.update, *plan.replace]) or any("portal" in p.name for p in plan.stale)
    with ui.working("Copiando"):
        job = write_files(plan, record)
    if rung:
        system.doorbell()
    gone = len(plan.stale) + len(plan.aside) + len(plan.junk)
    ui.good(f"{len(plan.create)} creados, {len(plan.update) + len(plan.replace)} actualizados, {len(plan.same)} sin cambios" + (f", {gone} retirados" if gone else ""))
    if job.saved:
        ui.good(f"Copia de seguridad de {len(job.saved)} archivos", paths.tilde(job.vault))

    if "sddm" in left:
        ui.quiet("Sin el paquete sddm no se prepara la pantalla de entrada.")
    else:
        entrance(door, args)
    if screens:
        externals()
    finish(record)

    live = system.session() == "hyprland"
    if live:
        # Si la sesión ya usa hyprland.lua, se recarga; si no, hay que volver a entrar.
        subprocess.run(["hyprctl", "reload"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if shell.running():
            shell.stop()
            shell.start()

    checks = [c for c in health.run() if not c.ok]
    if checks:
        ui.section("Por revisar")
        for check in checks:
            ui.bad(f"{check.title}: {check.detail}", check.fix)

    ui.section("Listo")
    if not live:
        ui.text("Entra en Hyprland desde tu gestor de sesión o, desde una consola, con:")
        ui.command("start-hyprland")
    else:
        ui.text("Cierra la sesión de Hyprland y vuelve a entrar para estrenarlo.")
    print()
    for keys, what in (("Super + W", "galería de fondos"), ("Super + V", "portapapeles"), ("Super + R", "reproductor"), ("Super + Espacio", "aplicaciones"),
                       ("Super + N", "notificaciones"), ("Super + K", "perfil de energía"), ("Super + A", "calendario, interruptores y sonido"), ("Super + ,", "ajustes"), ("Super + Intro", "terminal")):
        print(f"    {ui.ink(f'{keys:<17}', ui.ROSE)}{what}")
    print()
    ui.quiet(f"Tus fondos van en {paths.tilde(layout.wallpapers_folder())}. Tus cambios de Hyprland, en ~/.config/hypr/user.lua.")
    ui.quiet("Para revisar la instalación: plisse doctor. Para quitarla: plisse uninstall.")
    print()
    return 0


# ---------------------------------------------------------------- desinstalación

# Lo que esos programas guardan en tu caché; sin ellos no lo va a leer nadie.
CACHES = {"fontconfig": "fontconfig", "kservice": "ksycoca6*", "dconf": "dconf"}


def forget_caches(packages: list[str]) -> None:
    home = paths.cache().parent
    for path in (p for name, pattern in CACHES.items() if name in packages for p in home.glob(pattern)):
        shutil.rmtree(path, ignore_errors=True) if path.is_dir() else path.unlink(missing_ok=True)
    for folder in (home, paths.state().parent, paths.state().parent.parent):
        try:
            folder.rmdir()          # solo si se han quedado vacías
        except OSError:
            pass


def uninstall(args: argparse.Namespace) -> int:
    ui.header(f"{NAME} {VERSION}", ["Desinstalación"], animate=False)
    record = files.load_record()
    if not record["files"] and not record["packages"]:
        ui.text("No hay ninguna instalación registrada para este usuario.")
        return 1
    todo = files.removal(record)
    # Los paquetes son de todo el equipo: con otra persona usando Plissé, se quedan.
    shared = greeter.shared() or monitors.shared()
    packages, needed = [], []
    if args.packages and not shared:
        held = ("sddm",) if args.sddm is False else ()          # quien deja su pantalla de entrada, conserva el programa
        packages, needed = system.removable([p for p in record["packages"] if p not in held])
    ui.section("Qué se va a hacer")
    ui.item(f"Quitar {len(todo.remove)} archivos de Plissé")
    if todo.edited:
        ui.item(f"Apartar {len(todo.edited)} archivos que has editado, sin borrarlos")
        for path in todo.edited[:8]:
            ui.quiet(paths.tilde(path))
    if todo.restore:
        ui.item(f"Devolver {len(todo.restore)} archivos que tenías antes")
        for _, path in todo.restore[:8]:
            ui.quiet(paths.tilde(path))
    for path, _ in todo.blocks:
        ui.item(f"Quitar las líneas de Plissé de {paths.tilde(path)}")
    ui.item("Devolver el tema anterior de KDE y GTK")
    door = greeter.installed() and args.sddm is not False
    if door:
        ui.item("Quitar tu parte de la pantalla de entrada" if greeter.shared() else "Quitar el tema de SDDM y dejar la entrada como estaba", "pide permiso de administrador")
        if greeter.shared():
            ui.quiet("El tema se queda: otra persona de este equipo lo usa.")
    screens = monitors.installed() and args.monitor
    if screens:
        ui.item("Quitar el permiso para monitores externos", "pide permiso de administrador")
    ui.item("Borrar los ajustes, el historial del portapapeles y la caché de Plissé")
    if packages:
        ui.item(f"Desinstalar {len(packages)} paquetes: los que instaló Plissé y sus dependencias", "pide permiso de administrador")
        ui.flow(packages)
    if needed:
        ui.item("Conservar " + ", ".join(needed), "otro programa los necesita")
    if record["packages"] and shared:
        ui.item("Conservar los paquetes", "otra persona de este equipo usa Plissé")
    elif record["packages"] and not args.packages:
        ui.item("Conservar los paquetes", "--no-packages")
    ui.item("Conservar tus fondos, tus capturas y las copias de seguridad de tus archivos")
    if args.dry_run:
        print()
        ui.text("Es una simulación: no se ha cambiado nada.")
        return 0
    if not ui.ask("¿Desinstalar Plissé?", default=False, assume=args.yes):
        ui.text("No se ha cambiado nada.")
        return 0

    ui.section("Desinstalación")
    if door:
        try:
            greeter.remove()
            ui.good("Pantalla de entrada como estaba")
        except (OSError, RuntimeError) as error:
            ui.bad("No se ha podido devolver la pantalla de entrada", str(error))
            ui.quiet("No se ha quitado nada más. Inténtalo otra vez o usa --no-sddm para dejar esa parte como está.")
            return 1
    if screens:
        try:
            monitors.remove()
            ui.good("Permiso de monitores externos retirado")
        except (OSError, RuntimeError) as error:
            ui.bad("No se ha podido quitar el permiso de monitores externos", str(error))
            ui.quiet("No se ha quitado nada más de tu carpeta. Inténtalo otra vez o usa --no-monitor para dejar esa parte como está.")
            return 1
    for label, action in (("Interfaz detenida", shell.stop), ("Procesos en segundo plano detenidos", system.stop_background), ("Aplicaciones predeterminadas anteriores", apps.detach), ("Tema e iconos de KDE anteriores", kde.detach), ("Modo de color e iconos de GTK anteriores", gtk.detach)):
        try:
            action()
            ui.good(label)
        except Exception as error:  # noqa: BLE001
            ui.quiet(f"{label}: {error}")
    aside = files.undo_all(record, todo, layout.generated())
    system.doorbell()
    ui.good("Archivos retirados y configuraciones anteriores en su sitio")
    if aside:
        ui.good("Lo que habías editado está en", paths.tilde(aside))
    files.record_file().unlink(missing_ok=True)
    files.bootstrap_file().unlink(missing_ok=True)
    vault = paths.state() / "backups"
    # Todo lo que Plissé ha ido guardando, incluida la copia descargada en la caché. Las copias de tus archivos, no.
    for path in (paths.config(), paths.cache(), paths.runtime(), *(p for p in paths.state().glob("*") if p != vault), *vault.glob(".*")):
        shutil.rmtree(path, ignore_errors=True) if path.is_dir() else path.unlink(missing_ok=True)
    ui.good("Ajustes, historial y caché borrados")
    if shutil.which("fc-cache"):
        subprocess.run(["fc-cache", "-f"], check=False, timeout=60, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for folder in (capture.folder(), vault, paths.state()):
        try:
            folder.rmdir()          # solo si están vacías: ni tus capturas ni las copias se borran
        except OSError:
            pass
    if vault.is_dir():
        ui.good("Tus copias de seguridad siguen en", paths.tilde(vault))
    # Los paquetes, al final: entre ellos puede ir el propio Python que está ejecutando esto.
    if packages:
        ui.section("Paquetes")
        if system.uninstall_packages(packages):
            ui.good(f"{len(packages)} paquetes desinstalados")
            forget_caches(packages)
        else:
            # Queda apuntado para que ./uninstall.sh pueda terminar el trabajo.
            files.save_record({"files": {}, "folders": [], "blocks": {}, "packages": record["packages"]})
            ui.bad("No se han podido desinstalar los paquetes", "El resto ya está quitado. El motivo que da pacman está arriba; para terminar:")
            ui.command(" ".join(system.as_root(["pacman", "-Rns", *packages])))
            print()
            return 1
    print()
    ui.text("Cierra la sesión para terminar.")
    print()
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(prog="install.sh", description=f"Instalador de {NAME}")
    sub = parser.add_subparsers(dest="action", required=True)
    one = sub.add_parser("install", help="instala o actualiza")
    one.add_argument("--source", required=True, help=argparse.SUPPRESS)
    one.add_argument("--no-packages", action="store_true", help="no instala paquetes")
    one.add_argument("--keyboard", metavar="CÓDIGO[:VARIANTE]", help="distribución de teclado, por ejemplo es o us:intl")
    two = sub.add_parser("uninstall", help="desinstala y restaura")
    two.add_argument("--purge", action="store_true", help=argparse.SUPPRESS)     # ya es lo normal; se acepta por costumbre
    two.add_argument("--no-packages", dest="packages", action="store_false", help="conserva los paquetes que instaló Plissé")
    door = one.add_mutually_exclusive_group()
    door.add_argument("--sddm", action="store_true", default=None, help="usa SDDM aunque ahora arranques con otra pantalla de entrada")
    door.add_argument("--no-sddm", dest="sddm", action="store_false", help="no toca la pantalla de entrada")
    two.add_argument("--no-sddm", dest="sddm", action="store_false", default=None, help="deja la pantalla de entrada como está")
    for each in (one, two):
        each.add_argument("--no-monitor", dest="monitor", action="store_false", help="no toca el permiso para monitores externos")
        each.add_argument("-y", "--yes", action="store_true", help="acepta el plan sin preguntar")
        each.add_argument("--dry-run", action="store_true", help="solo muestra lo que haría")
    args = parser.parse_args()
    sys.stdout.reconfigure(line_buffering=True)     # en orden con lo que escriba pacman, también en un archivo
    with open(paths.runtime() / "setup.lock", "w") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            ui.bad("Ya hay otra instalación en marcha")
            return 1
        try:
            return install(args) if args.action == "install" else uninstall(args)
        except KeyboardInterrupt:
            print("\n\n  Cancelado.\n")
            return 130
        except EOFError:
            print("\n\n  Sin respuesta: no se ha seguido adelante.\n")
            return 1
        except (OSError, ValueError, RuntimeError) as error:
            print()
            ui.bad("La instalación se ha detenido", str(error))
            return 1


if __name__ == "__main__":
    sys.exit(main())
