"""La pantalla de entrada (SDDM), sobre una raíz ficticia: nunca toca la del sistema."""

import getpass
import os
import re
import sys
import unittest

from tests import test_setup

ROOT = test_setup.ROOT

CONF = "[Autologin]\nUser=nadie\n\n[Theme]\n# mi tema\nCurrent=maya\nCursorSize=32\n\n[Users]\nMinimumUid=1000\n"
THEME = "usr/share/sddm/themes/plisse"
UNIT = "etc/systemd/system/display-manager.service"


class Entrance(unittest.TestCase):
    # Solo las herramientas de la otra clase: heredarla repetiría sus pruebas.
    setUp, put = test_setup.Installer.setUp, test_setup.Installer.put
    run_setup, install = test_setup.Installer.run_setup, test_setup.Installer.install

    def system(self, name, text=""):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8")
        return path

    def boots(self, manager):
        link = self.root / UNIT
        link.parent.mkdir(parents=True, exist_ok=True)
        link.symlink_to(f"/usr/lib/systemd/system/{manager}.service")

    def tree(self):
        return {str(p.relative_to(self.root)): (os.readlink(p) if p.is_symlink() else p.read_bytes() if p.is_file() else None) for p in self.root.rglob("*")}

    @property
    def mine(self):
        return self.root / "var/lib/plisse/greeter" / getpass.getuser()

    def test_without_sddm_the_system_is_left_alone(self):
        self.assertIn("No tocar la pantalla de entrada", self.install("--yes", "--no-monitor").stdout)
        self.assertEqual(self.tree(), {})

    def test_simulation_and_refusal_change_nothing(self):
        self.system("usr/bin/sddm")
        self.system("etc/sddm.conf", CONF)
        before = self.tree()
        out = self.install("--dry-run").stdout
        self.assertIn("/usr/share/sddm/themes/plisse", out)
        self.assertIn("«maya»", out)
        self.assertIn("--no-sddm", self.install("--yes", "--no-sddm", "--no-monitor").stdout)
        self.assertEqual(self.tree(), before)

    def test_install_twice_then_uninstall_restores_the_entrance(self):
        self.system("usr/bin/sddm")
        self.system("etc/sddm.conf", CONF)
        before = self.tree()
        self.install()
        self.assertEqual((self.root / "etc/sddm.conf").read_text(), CONF.replace("Current=maya", "Current=plisse"))
        self.assertEqual(os.readlink(self.root / UNIT), "/usr/lib/systemd/system/sddm.service")
        self.assertIn("QtVersion=6", (self.root / THEME / "metadata.desktop").read_text())
        look = (self.mine / "theme.conf").read_text()
        self.assertRegex(look, r'(?m)^mode=dark$')
        self.assertRegex(look, r'(?m)^colors="ground:#[0-9a-f]{6} ')
        self.assertTrue((self.mine / "wallpaper.jpg").stat().st_size > 1000)

        self.assertIn('Option "XkbLayout" "es"', (self.root / "etc/X11/xorg.conf.d/90-plisse-teclado.conf").read_text())

        stamp = (self.root / THEME).stat().st_mtime_ns
        again = self.install().stdout
        self.assertIn("ya estaban al día", again)
        self.assertEqual((self.root / THEME).stat().st_mtime_ns, stamp)
        self.assertEqual(len(list((self.root / "var/lib/plisse/copias").iterdir())), 1)

        self.run_setup("uninstall", "--yes")
        after = {k: v for k, v in self.tree().items() if not k.startswith("var")}
        empty = {k for k, v in after.items() if v is None}
        self.assertEqual({k: v for k, v in after.items() if k not in empty}, {k: v for k, v in before.items() if v is not None})
        self.assertFalse((self.root / THEME).exists())
        self.assertFalse(self.mine.exists())
        self.assertEqual(next((self.root / "var/lib/plisse/copias").iterdir()).read_text(), CONF)

    def test_another_entrance_is_only_changed_on_request(self):
        self.system("usr/bin/sddm")
        self.boots("gdm")
        before = self.tree()
        self.assertIn("arranca con gdm", self.install("--yes", "--no-monitor").stdout)
        self.assertEqual(self.tree(), before)
        self.install("--yes", "--sddm")
        self.assertEqual(os.readlink(self.root / UNIT), "/usr/lib/systemd/system/sddm.service")
        self.run_setup("uninstall", "--yes")
        self.assertEqual(os.readlink(self.root / UNIT), "/usr/lib/systemd/system/gdm.service")

    def test_a_foreign_theme_with_the_same_name_survives(self):
        self.system("usr/bin/sddm")
        self.system(f"{THEME}/Main.qml", "// de otra persona\n")
        out = self.install().stdout
        self.assertIn("no es de Plissé", out)
        self.assertEqual((self.root / THEME / "Main.qml").read_text(), "// de otra persona\n")
        self.assertFalse((self.root / "etc/sddm.conf.d").exists())
        self.assertTrue((self.home / ".config/hypr/hyprland.lua").exists())

    def test_the_theme_stays_while_someone_else_uses_it(self):
        self.system("usr/bin/sddm")
        self.boots("sddm")
        self.install()
        self.system("var/lib/plisse/greeter/otra/theme.conf", "[General]\n")
        self.run_setup("uninstall", "--yes")
        self.assertFalse(self.mine.exists())
        self.assertTrue((self.root / THEME / "Main.qml").exists())
        self.assertTrue((self.root / "etc/sddm.conf.d/zz-plisse.conf").exists())

    def test_the_theme_carries_everything_it_imports(self):
        sys.path[:0] = [f"{ROOT}/installer", f"{ROOT}/lib"]
        from plisse_setup import greeter
        files = greeter.compose(ROOT)
        kinds = {name.rsplit("/", 1)[-1][:-4] for name in files if name.endswith(".qml")}
        for name, data in files.items():
            if not name.endswith(".qml"):
                continue
            text = data.decode()
            self.assertNotRegex(text, r"import (qs|Quickshell)|@compartido@", name)
            for shader in re.findall(r"shaders/([\w.]+)", text):
                self.assertIn(f"shaders/{shader}", files, name)
            for font in re.findall(r'\.\./(fonts/[^"]+)', text):
                self.assertIn(font, files, name)
        shell = {p.stem for p in (ROOT / "shell").rglob("*.qml")}
        for name in (n for n in files if n.endswith(".qml")):
            used = set(re.findall(r"^\s*(?:\w+: )?([A-Z]\w+) \{", files[name].decode(), re.M)) & shell - {"Settings"}      # ese es el de QtCore
            self.assertLessEqual(used, kinds, f"{name} usa una pieza que no viaja con el tema")


if __name__ == "__main__":
    unittest.main()
