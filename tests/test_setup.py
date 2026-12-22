"""El instalador, en una carpeta personal de usar y tirar: nunca toca la real."""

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

        self.run_setup("uninstall", "--yes", "--purge")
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
        self.run_setup("uninstall", "--yes", "--purge")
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
        self.run_setup("uninstall", "--yes", "--purge")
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
        self.run_setup("uninstall", "--yes")
        self.assertFalse(user.exists())
        self.assertIn("-- mis atajos\n", [p.read_text() for p in (self.home / ".local/state/plisse/backups").rglob("user.lua")])

    def test_clean_home_ends_clean(self):
        self.install()
        # Un uso normal de la orden: Python guarda su caché junto al motor.
        env = {k: v for k, v in self.env.items() if not k.startswith("PYTHON")}
        subprocess.run([self.home / ".local/bin/plisse", "library"], env=env, check=True, capture_output=True, timeout=60)
        self.assertTrue(list((self.home / ".local/share/plisse/lib").rglob("__pycache__")))
        self.run_setup("uninstall", "--yes", "--purge")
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
        import hashlib
        data["files"][str(old)] = {"sha": hashlib.sha256(b"x").hexdigest()}
        record.write_text(json.dumps(data))
        self.install()
        self.assertFalse(old.exists())


if __name__ == "__main__":
    unittest.main()
