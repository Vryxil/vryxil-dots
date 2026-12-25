"""El instalador, en una carpeta personal de usar y tirar: nunca toca la real."""

import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from xml.dom import minidom

ROOT = Path(__file__).resolve().parent.parent
KITTY = "font_size 14\nbackground #000000"           # sin salto final, a propósito
KDE = "[General]\nColorScheme=BreezeDark\nTerminalApplication=foot\n\n[Icons]\nTheme=Papirus\n\n[Propio]\nclave=1\n"
CONF = "input {\n    kb_layout = latam\n    kb_variant = deadtilde\n}\n"


class Installer(unittest.TestCase):
    def setUp(self):
        self.home = Path(tempfile.mkdtemp(prefix="plisse-prueba-"))
        self.addCleanup(shutil.rmtree, self.home, True)
        (self.home / "run").mkdir(mode=0o700)
        # Raíz ficticia: nada de esto pide permisos ni toca la pantalla de entrada de verdad.
        self.root = Path(tempfile.mkdtemp(prefix="plisse-raiz-"))
        self.addCleanup(shutil.rmtree, self.root, True)
        self.env = {"PLISSE_SYSROOT": str(self.root), "HOME": str(self.home), "PATH": "/usr/bin:/bin", "LANG": "es_ES.UTF-8", "XDG_RUNTIME_DIR": str(self.home / "run"),
                    "PYTHONPATH": f"{ROOT}/installer:{ROOT}/lib", "PYTHONDONTWRITEBYTECODE": "1"}

    def put(self, name, text):
        path = self.home / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def run_setup(self, *args, ok=True):
        done = subprocess.run([sys.executable, "-m", "plisse_setup", *args], env=self.env, capture_output=True, text=True, stdin=subprocess.DEVNULL, timeout=120)
        if ok:
            self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        return done

    def install(self, *args, **kw):
        return self.run_setup("install", "--source", str(ROOT), "--no-packages", *(args or ("--yes",)), **kw)

    def snapshot(self):
        return {str(p.relative_to(self.home)): (os.readlink(p) if p.is_symlink() else p.read_bytes())
                for p in self.home.rglob("*") if (p.is_file() or p.is_symlink()) and "run" != p.relative_to(self.home).parts[0]}

    def mine(self):
        self.put(".config/kitty/kitty.conf", KITTY)
        self.put(".config/kdeglobals", KDE)
        self.put(".config/hypr/hyprland.conf", CONF)
        self.put(".config/hypr/hyprland.lua", "-- la mía\n")
        self.put(".config/dolphinrc", "[MainWindow]\nMenuBar=Enabled\n")
        self.put(".config/otra/cosa.txt", "intacta")

    def test_simulation_changes_nothing(self):
        self.mine()
        before = self.snapshot()
        out = self.install("--dry-run").stdout
        self.assertIn("simulación", out)
        self.assertIn("~/.config/hypr/hyprland.lua", out)
        self.assertEqual(before, self.snapshot())

    def test_without_terminal_it_refuses_instead_of_assuming(self):
        before = self.snapshot()
        self.assertNotEqual(self.install("--keyboard", "es", ok=False).returncode, 0)
        self.assertEqual(before, self.snapshot())

    def test_install_twice_then_uninstall_restores_everything(self):
        self.mine()
        before = self.snapshot()
        self.install()
        kitty = (self.home / ".config/kitty/kitty.conf").read_text()
        self.assertTrue(kitty.index("plisse/kitty.conf") < kitty.index("font_size 14") < kitty.index("plisse/colors.conf"))
        self.assertIn('kb_layout  = "latam"', (self.home / ".config/hypr/user.lua").read_text())
        self.assertIn('kb_variant = "deadtilde"', (self.home / ".config/hypr/user.lua").read_text())
        self.assertEqual((self.home / ".config/hypr/hyprland.conf").read_text(), CONF)
        self.assertEqual((self.home / ".config/dolphinrc").read_text(), "[MainWindow]\nMenuBar=Enabled\n")
        kde = (self.home / ".config/kdeglobals").read_text()
        self.assertIn("ColorScheme=Plisse", kde)
        self.assertIn("TerminalApplication=foot", kde)
        self.assertIn("clave=1", kde)
        saved = list((self.home / ".local/state/plisse/backups").rglob("hyprland.lua"))
        self.assertEqual([p.read_text() for p in saved], ["-- la mía\n"])

        # Repetir no duplica nada ni crea copias nuevas.
        copies = len(list((self.home / ".local/state/plisse/backups").rglob("*")))
        out = self.install().stdout
        self.assertIn("ya estaban al día", out)
        self.assertEqual((self.home / ".config/kitty/kitty.conf").read_text().count("include plisse/colors.conf"), 1)
        self.assertEqual(len(list((self.home / ".local/state/plisse/backups").rglob("*"))), copies)

        self.run_setup("uninstall", "--yes")
        after = self.snapshot()
        for name, data in before.items():
            self.assertEqual(after.get(name), data, name)
        # Las cachés de fontconfig y KDE son de esos programas, no nuestras.
        left = [n for n in after if n not in before and not n.startswith((".cache/fontconfig/", ".cache/ksycoca6", ".local/state/plisse/backups/"))]
        self.assertEqual(left, [], "han quedado restos")
        self.assertIn("-- la mía\n", [p.read_text() for p in (self.home / ".local/state/plisse/backups").rglob("hyprland.lua")])

    def test_chosen_icons_are_undone_too(self):
        self.mine()
        self.put(".local/share/icons/Nube/index.theme", "[Icon Theme]\nName=Nube\nDirectories=apps\n\n[apps]\nSize=48\n")
        before = self.snapshot()
        self.install()
        plisse = str(self.home / ".local/bin/plisse")
        self.assertTrue((self.home / ".local/share/plisse/lib/plisse/brightness.sh").is_file())
        for order in (["icons", "set", "nube"], ["config", "appearance.pleatedFolders", "true"]):
            subprocess.run([plisse, *order], env=self.env, check=True, capture_output=True, timeout=60)
        self.assertIn("Theme=Plisse-Nube\n", (self.home / ".config/kdeglobals").read_text())
        self.assertTrue((self.home / ".local/share/icons/Plisse-Nube/places/scalable/folder.svg").is_file())
        self.run_setup("uninstall", "--yes")
        after = self.snapshot()
        for name, data in before.items():
            self.assertEqual(after.get(name), data, name)
        self.assertEqual([p.name for p in (self.home / ".local/share/icons").iterdir()], ["Nube"])

    def test_chosen_apps_are_undone_too(self):
        self.mine()
        for name, kind in (("visor", "image/png"), ("carpetas", "inode/directory")):
            self.put(f".local/share/applications/{name}.desktop", f"[Desktop Entry]\nType=Application\nName={name}\nExec=sh %U\nMimeType={kind};\nCategories=FileManager;TerminalEmulator;\n")
        self.put(".config/mimeapps.list", "[Default Applications]\nimage/png=mio.desktop\ninode/directory=carpetas.desktop\n")
        before = self.snapshot()
        self.install()
        listing = self.home / ".config/mimeapps.list"
        self.assertIn("inode/directory=carpetas.desktop", listing.read_text())     # ya había una elegida: se respeta
        for role, app in (("images", "visor"), ("terminal", "carpetas")):
            subprocess.run([str(self.home / ".local/bin/plisse"), "apps", "set", role, app], env=self.env, check=True, capture_output=True, timeout=60)
        self.assertIn("image/png=visor.desktop", listing.read_text())
        self.assertIn('plisse.terminal = "sh"', (self.home / ".config/hypr/plisse/generated/apps.lua").read_text())
        self.assertIn("TerminalService=carpetas.desktop", (self.home / ".config/kdeglobals").read_text())
        self.run_setup("uninstall", "--yes")
        after = self.snapshot()
        for name, data in before.items():
            self.assertEqual(after.get(name), data, name)

    def test_monitors_get_their_permission_and_lose_it(self):
        """Lo único que esto escribe fuera de la carpeta personal, sobre una raíz ficticia."""
        def written():
            return {str(p.relative_to(self.root)): p.stat().st_mode & 0o777 for p in self.root.rglob("*") if p.is_file()}
        plan = self.install("--dry-run").stdout
        self.assertIn("monitores externos", plan)
        self.assertNotIn("monitores externos", self.install("--yes", "--no-monitor").stdout)
        self.assertEqual(written(), {})
        self.install()
        want = {"etc/modules-load.d/plisse-monitor.conf": 0o644, "etc/udev/rules.d/70-plisse-monitor.rules": 0o644, "usr/lib/plisse/screen-range": 0o755,
                "usr/share/polkit-1/actions/org.plisse.monitor.policy": 0o644, "var/lib/plisse/monitor.json": 0o644}
        self.assertEqual(written(), want)
        minidom.parse(str(self.root / "usr/share/polkit-1/actions/org.plisse.monitor.policy"))
        self.assertNotIn("Monitores externos", self.install().stdout)       # ya está al día: no vuelve a pedir permiso
        # Si otra persona del equipo lo usa, se queda hasta que se vaya la última.
        record = self.root / "var/lib/plisse/monitor.json"
        mine = record.read_text()
        record.write_text(json.dumps({"users": ["otra", *json.loads(mine)["users"]]}))
        self.run_setup("uninstall", "--yes")
        self.assertEqual(json.loads(record.read_text())["users"], ["otra"])
        record.write_text(mine)
        self.install("--yes", "--no-monitor")
        self.run_setup("uninstall", "--yes")
        self.assertEqual(written(), {})
        self.assertFalse((self.root / "usr/lib/plisse").exists())

    def packages(self, *owned):
        """Un pacman de mentira: «kitty» lo necesita otro programa y «huerfana» es una dependencia que se va con el resto."""
        tools, log = self.home / "run/bin", self.home / "run/pacman.log"
        tools.mkdir(exist_ok=True)
        fake = tools / "pacman"
        fake.write_text(f"""#!/bin/sh
case "$1" in
    -Qq) printf '%s\\n' hyprland kitty sddm git python kservice ajeno ;;
    -Rs) shift 4
         case " $* " in *" kitty "*) echo ":: removing kitty breaks dependency 'kitty' required by ajeno"; exit 1 ;; esac
         printf '%s\\n' "$@" huerfana ;;
    -Rns) echo "$@" >>"{log}"; [ ! -e "{tools}/falla" ] ;;
esac
""")
        fake.chmod(0o755)
        (tools / "systemctl").write_text("#!/bin/sh\n")
        (tools / "systemctl").chmod(0o755)
        self.env["PATH"] = f"{tools}:/usr/bin:/bin"
        record = self.home / ".local/state/plisse/install.json"
        data = json.loads(record.read_text())
        data["packages"] = list(owned)
        record.write_text(json.dumps(data))
        return tools, log

    def test_uninstall_takes_its_packages_and_their_dependencies(self):
        self.install()
        _, log = self.packages("hyprland", "kitty", "sddm", "kservice", "quitado-a-mano")
        self.put(".cache/ksycoca6_x", "menú")
        self.put(".local/state/plisse/bootstrap", "python\ngit\n")
        plan = self.run_setup("uninstall", "--dry-run").stdout
        self.assertIn("Desinstalar 6 paquetes", plan)
        self.assertIn("Conservar kitty", plan)
        self.assertFalse(log.exists())
        self.run_setup("uninstall", "--yes")
        self.assertEqual(log.read_text(), "-Rns --noconfirm git huerfana hyprland kservice python sddm\n")
        self.assertFalse(list(self.home.glob(".cache/ksycoca6*")))
        self.assertFalse((self.home / ".local/state/plisse").exists())
        self.assertFalse((self.home / ".config/plisse").exists())

    def test_packages_can_be_kept(self):
        self.install()
        _, log = self.packages("hyprland", "sddm")
        self.run_setup("uninstall", "--yes", "--no-packages")
        self.assertFalse(log.exists())
        self.install()
        self.packages("hyprland", "sddm")
        self.run_setup("uninstall", "--yes", "--no-sddm")
        self.assertEqual(log.read_text(), "-Rns --noconfirm huerfana hyprland\n")

    def test_packages_that_could_not_be_removed_are_not_forgotten(self):
        self.install()
        tools, log = self.packages("hyprland")
        (tools / "falla").touch()
        self.assertEqual(self.run_setup("uninstall", "--yes", ok=False).returncode, 1)
        (tools / "falla").unlink()
        self.run_setup("uninstall", "--yes")
        self.assertEqual(log.read_text().count("-Rns --noconfirm huerfana hyprland"), 2)
        self.assertFalse((self.home / ".local/state/plisse").exists())

    def test_edited_files_are_never_lost(self):
        self.install()
        look = self.home / ".config/hypr/plisse/look.lua"
        look.write_text("-- editado por mí\n")
        user = self.home / ".config/hypr/user.lua"
        user.write_text("-- mis atajos\n")
        self.install()
        self.assertEqual(user.read_text(), "-- mis atajos\n")
        self.assertNotEqual(look.read_text(), "-- editado por mí\n")
        self.assertIn("-- editado por mí\n", [p.read_text() for p in (self.home / ".local/state/plisse/backups").rglob("look.lua")])
        self.put(".config/plisse/settings.json", "{}")
        self.run_setup("uninstall", "--yes")
        self.assertFalse((self.home / ".config/plisse").exists())
        self.assertFalse(list((self.home / ".local/state/plisse/backups").rglob("settings.json")))
        self.assertFalse(user.exists())
        self.assertIn("-- mis atajos\n", [p.read_text() for p in (self.home / ".local/state/plisse/backups").rglob("user.lua")])

    def test_clean_home_ends_clean(self):
        self.install()
        # Un uso normal de la orden: Python guarda su caché junto al motor.
        env = {k: v for k, v in self.env.items() if not k.startswith("PYTHON")}
        subprocess.run([self.home / ".local/bin/plisse", "library"], env=env, check=True, capture_output=True, timeout=60)
        self.assertTrue(list((self.home / ".local/share/plisse/lib").rglob("__pycache__")))
        self.run_setup("uninstall", "--yes")
        left = [str(p.relative_to(self.home)) for p in self.home.rglob("*")]
        left = [n for n in left if not n.startswith((".cache", "run", "Pictures"))]
        self.assertLessEqual(set(left), {".config", ".local", ".local/share", ".local/state"})

    def test_symlinked_config_is_preserved(self):
        """Quien usa stow tiene enlaces: se guarda el enlace, no se escribe en su repositorio."""
        real = self.put("dotfiles/hyprland.lua", "-- repositorio ajeno\n")
        link = self.home / ".config/hypr/hyprland.lua"
        link.parent.mkdir(parents=True)
        link.symlink_to(real)
        self.install()
        self.assertEqual(real.read_text(), "-- repositorio ajeno\n")
        self.assertFalse(link.is_symlink())
        self.run_setup("uninstall", "--yes")
        self.assertTrue(link.is_symlink())
        self.assertEqual(link.read_text(), "-- repositorio ajeno\n")

    @unittest.skipIf(os.getuid() == 0, "root puede escribir en cualquier sitio")
    def test_failure_rolls_back(self):
        self.mine()
        locked = self.home / ".config/kitty/plisse"
        locked.mkdir()
        locked.chmod(0o500)
        before = self.snapshot()
        out = self.install(ok=False)
        locked.chmod(0o700)
        self.assertEqual(out.returncode, 1)
        self.assertIn("Todo está como antes", out.stdout)
        after = {k: v for k, v in self.snapshot().items() if "/state/" not in k}
        self.assertEqual(before, after)

    def test_new_version_removes_what_it_no_longer_ships(self):
        self.install()
        record = self.home / ".local/state/plisse/install.json"
        old = self.put(".local/share/plisse/shell/viejo.qml", "x")
        data = json.loads(record.read_text())
        data["files"][str(old)] = {"sha": hashlib.sha256(b"x").hexdigest()}
        record.write_text(json.dumps(data))
        self.install()
        self.assertFalse(old.exists())

    def test_an_update_leaves_no_leftovers(self):
        """Lo que se puede haber quedado por el camino desde la primera versión, sin perder nada de nadie."""
        self.install()
        clean = self.snapshot()
        code, state = ".local/share/plisse/", self.home / ".local/state/plisse"
        tag = sys.implementation.cache_tag
        cache = code + "lib/plisse/__pycache__/"
        for name in (f"retirado.{tag}.pyc", "cli.cpython-39.pyc", f"cli.{tag}.pyc"):
            self.put(cache + name, "x")
        self.put(code + "shell/surfaces/.Bar.qml.plisse-nuevo", "a medias")
        self.put(".config/hypr/plisse/.look.lua.plisse-nuevo", "a medias")
        self.put(".local/state/plisse/backups/.2026-01-01_000000/abc", "copia de trabajo")
        self.put(code + "shell/viejas/Suelta.qml", "sin registrar")
        edited = self.put(code + "shell/surfaces/Lantern.qml", "cambiada por mí")
        moved = self.put(".config/kitty/plisse/vieja/tema.conf", "de Plissé")
        original = self.put(".local/state/plisse/backups/antes/tema.conf", "la mía")
        gone = self.home / code / "shell/ya-no-esta.qml"
        self.put(code + "wallpapers/mio.jpg", "mío")
        record = state / "install.json"
        data = json.loads(record.read_text())
        data["files"] |= {str(edited): {"sha": "0" * 64}, str(gone): {"sha": "0" * 64},
                          str(moved): {"sha": hashlib.sha256(b"de Pliss\xc3\xa9").hexdigest(), "original": str(original)}}
        data["folders"].append(str(moved.parent))
        record.write_text(json.dumps(data))

        before = self.snapshot()
        plan = self.install("--dry-run").stdout
        self.assertIn("Retirar 1 archivos", plan)
        self.assertIn("Apartar 2 archivos", plan)
        self.assertIn("Lantern.qml", plan)
        self.assertIn("Borrar 4 restos", plan)
        self.assertEqual(before, self.snapshot())

        self.install()
        after = self.snapshot()
        extra = {n for n in after if n not in clean and "/backups/" not in n}
        self.assertEqual(extra, {cache + f"cli.{tag}.pyc", code + "wallpapers/mio.jpg", ".config/kitty/plisse/vieja/tema.conf"})
        self.assertEqual(moved.read_text(), "la mía")                   # vuelve la que había antes de Plissé
        kept = {p.name: p.read_text() for p in (state / "backups").rglob("*") if p.is_file()}
        self.assertEqual(kept, {"Lantern.qml": "cambiada por mí", "Suelta.qml": "sin registrar", "tema.conf": "la mía"})
        self.assertFalse((self.home / code / "shell/viejas").exists())
        self.assertFalse(list((state / "backups").glob(".*")))
        self.assertFalse(set(json.loads(record.read_text())["files"]) & {str(edited), str(gone), str(moved)})
        self.assertIn("ya estaban al día", self.install().stdout)

    def test_a_retouched_file_does_not_come_back_as_if_it_were_older_than_plisse(self):
        """Lo que se retoca es de Plissé: al actualizar se aparta y al desinstalar no vuelve. Lo que ya estaba antes, sí."""
        mine = self.put(".config/hypr/hyprland.lua", "-- la mía\n")
        self.install()
        fold, look = self.home / ".local/share/plisse/shell/design/Fold.qml", self.home / ".config/hypr/plisse/look.lua"
        for path in (fold, look, mine):
            path.write_text("retocado")
        self.install()
        self.assertNotIn("retocado", [p.read_text() for p in (fold, look, mine)])
        kept = [p.name for p in (self.home / ".local/state/plisse/backups").rglob("*") if p.is_file() and p.read_bytes() == b"retocado"]
        self.assertEqual(sorted(kept), ["Fold.qml", "hyprland.lua", "look.lua"])
        # Un registro perdido, o escrito por una versión que lo apuntaba mal, tampoco los convierte en anteriores.
        fold.write_text("retocado")
        record = self.home / ".local/state/plisse/install.json"
        data = json.loads(record.read_text())
        del data["files"][str(fold)]
        record.write_text(json.dumps(data))
        self.install()
        self.run_setup("uninstall", "--yes")
        self.assertFalse((self.home / ".local/share/plisse").exists())
        self.assertFalse(look.exists())
        self.assertEqual(mine.read_text(), "-- la mía\n")

    @unittest.skipUnless(shutil.which("git"), "hace falta git")
    def test_the_downloaded_copy_keeps_only_the_last_version(self):
        """install.sh sin copia propia: de la versión anterior no queda nada, y git no deja en segundo plano otra limpieza que choque con la suya."""
        git = ["git", "-c", "user.name=x", "-c", "user.email=x@x", "-c", "commit.gpgsign=false"]
        repo = self.home / "repo"
        shutil.copytree(ROOT / "installer", repo / "installer")
        (repo / "installer/plisse_setup/__main__.py").write_text("")       # solo interesa la descarga
        subprocess.run(["git", "init", "-q", "-b", "main", repo], check=True)
        release = self.put("etc/os-release", "ID=arch\n")
        script = (ROOT / "install.sh").read_text().replace("/etc/os-release", str(release)).replace("command -v pacman", "true").replace('[ "$(id -u)" -ne 0 ]', "true")
        env = {**self.env, "PLISSE_REPO": f"file://{repo}", "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_TRACE": str(self.home / "git.log")}
        for turn in range(3):
            self.put("repo/shell/shell.qml", f"versión {turn}")
            subprocess.run([*git, "-C", repo, "add", "-A"], check=True)
            subprocess.run([*git, "-C", repo, "commit", "-q", "-m", str(turn)], check=True)
            subprocess.run(["bash", "-c", script], env=env, check=True, capture_output=True, timeout=60, stdin=subprocess.DEVNULL)
            copy = self.home / ".cache/plisse/source"
            held = subprocess.run(["git", "-C", copy, "cat-file", "--batch-all-objects", "--batch-check"], capture_output=True, text=True, check=True).stdout
            self.assertEqual(held.count(" commit "), 1, f"vuelta {turn}")
            self.assertEqual((copy / "shell/shell.qml").read_text(), f"versión {turn}")
        trace = (self.home / "git.log").read_text()
        self.assertIn("fetch --quiet", trace)
        self.assertNotIn("maintenance run", trace)

    def test_the_chooser_is_only_announced_if_it_can_run(self):
        """Un selector anunciado que no arranca dejaría a las aplicaciones sin poder abrir ni guardar."""
        home = self.home / ".local/share"
        files = [home / "xdg-desktop-portal/portals/plisse.portal", home / "xdg-desktop-portal/hyprland-portals.conf",
                 home / "dbus-1/services/org.freedesktop.impl.portal.desktop.plisse.service"]
        fake = self.put("falso/gi/repository/__init__.py", "Gio = None\n").parents[2]
        (fake / "gi/__init__.py").write_text("")
        plain = self.env["PYTHONPATH"]
        self.env["PYTHONPATH"] = f"{plain}:{fake}"
        self.install()
        self.assertTrue(all(f.is_file() for f in files))
        self.assertIn(f"Exec={self.home}/.local/bin/plisse portal\n", files[2].read_text())
        self.assertIn("ya estaban al día", self.install().stdout)
        # Si la pieza desaparece, también el anuncio. En los equipos con el módulo de verdad se tapa.
        (fake / "gi/__init__.py").write_text("raise ImportError\n")
        self.env["PYTHONPATH"] = f"{fake}:{plain}"
        self.assertIn("ventana de GTK", self.install().stdout)
        self.assertFalse(any(f.exists() for f in files))
        (fake / "gi/__init__.py").write_text("")
        self.install()
        self.assertTrue(all(f.is_file() for f in files))
        self.run_setup("uninstall", "--yes")
        self.assertFalse(any(f.exists() for f in files))

    def test_programs_find_the_sounds_and_lose_them(self):
        self.mine()
        self.install()
        theme = self.home / ".local/share/sounds/Plisse"
        self.assertIn("Directories=stereo", (theme / "index.theme").read_text())
        ours = {f.read_bytes() for f in (ROOT / "shell/sounds").glob("*.oga")}
        names = list((theme / "stereo").iterdir())
        self.assertGreater(len(names), 20)
        for sound in names:
            self.assertIn(sound.read_bytes(), ours, sound.name)
        kde = self.home / ".config/kdeglobals"
        self.assertIn("[Sounds]\nTheme=Plisse\n", kde.read_text())
        self.run_setup("uninstall", "--yes")
        self.assertFalse(theme.exists())
        self.assertNotIn("Plisse", kde.read_text())

    def test_a_linked_folder_is_not_searched(self):
        self.install()
        shell = self.home / ".local/share/plisse/shell"
        mine = self.home / "mi-copia"
        shell.rename(mine)
        shell.symlink_to(mine)
        self.put("mi-copia/surfaces/MiPantalla.qml", "la estoy escribiendo")
        self.install()
        self.assertEqual((mine / "surfaces/MiPantalla.qml").read_text(), "la estoy escribiendo")

    def test_only_offers_to_remove_packages_nobody_needs(self):
        tools = self.home / "bin"
        tools.mkdir()
        fake = tools / "pacman"
        env = {**self.env, "PATH": f"{tools}:/usr/bin:/bin"}
        ask = "from pathlib import Path; from plisse_setup import system; print(system.retired(%r, Path.home() / '.config'))"
        for owned, needed, want in ((["playerctl"], "None", ["playerctl"]), (["playerctl"], "waybar", []), (["kitty"], "None", [])):
            fake.write_text(f"#!/bin/sh\necho 'Required By     : {needed}'\n")
            fake.chmod(0o755)
            done = subprocess.run([sys.executable, "-c", ask % owned], env=env, capture_output=True, text=True, check=True)
            self.assertEqual(done.stdout.strip(), str(want))
        fake.write_text("#!/bin/sh\necho 'Required By     : None'\n")
        self.put(".config/hypr/user.lua", 'hl.bind("SUPER + B", hl.dsp.exec_cmd("playerctl next"))\n')
        done = subprocess.run([sys.executable, "-c", ask % ["playerctl"]], env=env, capture_output=True, text=True, check=True)
        self.assertEqual(done.stdout.strip(), "[]")


if __name__ == "__main__":
    unittest.main()
