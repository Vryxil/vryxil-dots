"""Motor: color, ajustes, INI de KDE, pantallas, portapapeles y biblioteca. No necesita sesión gráfica."""

import io
import json
import os
import random
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "lib"))

from PIL import Image

from plisse import apps, capture, clipboard, display, icons, library, settings
from plisse.color import extract, palette, presets
from plisse.targets import ini, kde


class Home(unittest.TestCase):
    """Cada prueba usa su propia carpeta personal."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory(prefix="plisse-motor-")
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)
        (self.home / "run").mkdir(mode=0o700)
        env = {"HOME": folder.name, "XDG_RUNTIME_DIR": str(self.home / "run"), "PATH": os.environ["PATH"]}
        patch = mock.patch.dict(os.environ, env, clear=True)
        patch.start()
        self.addCleanup(patch.stop)


class Colour(unittest.TestCase):
    def test_any_wallpaper_gives_a_readable_palette(self):
        dice = random.Random(7)
        for _ in range(400):
            seed = extract.Seed(dice.random(), dice.random() * 360, dice.random() * .06,
                                [[dice.random(), dice.random() * .32, dice.random() * 360, 1] for _ in range(dice.randint(0, 4))])
            for mode in palette.MODES:
                self.assertEqual(palette.audit(palette.build(seed, mode)), [], (mode, seed))

    def test_presets_are_readable(self):
        for name, seed in presets.PRESETS.items():
            for mode in palette.MODES:
                self.assertEqual(palette.audit(palette.build(seed, mode)), [], (name, mode))

    def test_light_is_not_an_inversion(self):
        seed = presets.PRESETS[presets.DEFAULT]
        dark, light = (palette.build(seed, m) for m in ("dark", "light"))
        inverted = "#" + "".join(f"{255 - int(dark['paper'][i:i + 2], 16):02x}" for i in (1, 3, 5))
        self.assertNotEqual(light["paper"].lower(), inverted)
        self.assertNotEqual(dark["accent"], light["accent"])

    def test_grey_image_still_works(self):
        seed = extract.from_image(Image.new("RGB", (64, 64), "#777"))
        self.assertEqual(palette.audit(palette.build(seed, "dark")), [])


class Ini(unittest.TestCase):
    TEXT = "# nota\n[General]\nA=1\nB=2\n\n[Otra][Sub]\nX=y\n"

    def test_only_touches_what_is_asked(self):
        out = ini.merge(self.TEXT, {"[General]": {"A": "9", "C": "3"}, "[Nueva]": {"K": "v"}})
        self.assertEqual(out, "# nota\n[General]\nA=9\nB=2\nC=3\n\n[Otra][Sub]\nX=y\n\n[Nueva]\nK=v\n")

    def test_round_trip(self):
        changes = {"[General]": {"A": "9", "C": "3"}, "[Nueva]": {"K": "v"}}
        before = ini.read(self.TEXT, changes)
        self.assertEqual(ini.merge(ini.merge(self.TEXT, changes), before), self.TEXT)

    def test_empty_file(self):
        changes = {"[Icons]": {"Theme": "Plisse"}}
        self.assertEqual(ini.merge(ini.merge("", changes), {"[Icons]": {"Theme": None}}), "")


class Settings(Home):
    def test_bad_values_fall_back(self):
        settings.file().parent.mkdir(parents=True)
        settings.file().write_text('{"appearance": {"mode": "neón", "motion": 7}, "inventado": 1}')
        self.assertEqual(settings.load()["appearance"], settings.DEFAULTS["appearance"])
        settings.file().write_text("esto no es json")
        self.assertEqual(settings.load(), settings.DEFAULTS)

    def test_rejects_unknown(self):
        with self.assertRaises((KeyError, ValueError)):
            settings.put("appearance.mode", "neón")
        with self.assertRaises((KeyError, ValueError)):
            settings.put("no.existe", 1)


def screen(name="DP-1", **over):
    modes = [{"width": 2560, "height": 1440, "hz": 144.0}, {"width": 1920, "height": 1080, "hz": 60.0}]
    return {"output": name, "enabled": True, "width": 2560, "height": 1440, "hz": 144.0, "x": 0, "y": 0, "scale": 1.0, "transform": 0,
            "vrr": 0, "bitdepth": 8, "mirror": "", "modes": modes, **over}


class Display(Home):
    def verify(self, wanted):
        with mock.patch.object(display, "layout", return_value=[screen(), screen("HDMI-A-1", x=2560)]):
            display.check(wanted)

    def test_valid(self):
        self.verify([screen(), screen("HDMI-A-1", x=2560)])
        self.verify([screen(transform=1), screen("HDMI-A-1", x=1440)])

    def test_dangerous_layouts_are_refused(self):
        for wanted in (
            [screen(enabled=False), screen("HDMI-A-1", enabled=False)],
            [screen(), screen("HDMI-A-1", mirror="DP-1", x=2560), screen("DP-9", x=9000)],
            [screen(hz=240.0)],
            [screen(scale=1.37)],
            [screen(), screen("HDMI-A-1", x=100)],
            [screen(mirror="DP-1")],
        ):
            with self.assertRaises(ValueError):
                self.verify(wanted)

    def test_scales_are_whole_pixels(self):
        for w, h in ((1920, 1080), (2560, 1440), (3840, 2160), (2880, 1800), (1366, 768)):
            options = display.scales(w, h)
            self.assertIn(1.0, options)
            for scale in options:
                self.assertAlmostEqual(w / scale, round(w / scale), places=2)

    def test_interface_data_is_validated(self):
        raw = {k: v for k, v in screen().items() if k != "modes"}
        self.assertEqual(display.parse(json.dumps([raw]))[0]["output"], "DP-1")
        for bad in ({**raw, "x": "0"}, {**raw, "transform": 12}, {**raw, "scale": 0}):
            with self.assertRaises(ValueError):
                display.parse(json.dumps([bad]))

    def test_names_cannot_inject_lua(self):
        self.assertNotIn('\n', display.rule(screen('DP-1" })\nos.execute("x')))


class Clipboard(Home):
    def store(self, data, kind="text", state="data"):
        saved = []
        stdin = mock.Mock(buffer=io.BytesIO(data))
        with mock.patch.dict(os.environ, CLIPBOARD_STATE=state), mock.patch.object(clipboard.sys, "stdin", stdin), \
                mock.patch.object(clipboard, "_excluded", return_value=False), \
                mock.patch.object(clipboard, "_cliphist", side_effect=lambda *a, data=None, cfg=None: saved.append(data)):
            clipboard.store(kind)
        return saved

    def test_stores_ordinary_things(self):
        self.assertEqual(self.store("una nota".encode()), [b"una nota"])
        self.assertEqual(self.store(b"\x89PNG", "image"), [b"\x89PNG"])

    def test_skips_sensitive_things(self):
        self.assertEqual(self.store(b"hunter2", state="sensitive"), [])
        for text in ("4111 1111 1111 1111", "-----BEGIN OPENSSH PRIVATE KEY-----\nabc", "ghp_" + "a1B2" * 9):
            self.assertEqual(self.store(text.encode()), [], text)

    def test_private_mode(self):
        clipboard.pause(True)
        self.assertEqual(self.store(b"algo"), [])
        clipboard.pause(False)
        self.assertEqual(self.store(b"algo"), [b"algo"])


class Brightness(Home):
    def ask(self, what, levels):
        """Ejecuta la orden con un brightnessctl de mentira y devuelve lo que se le pide."""
        tool = self.home / "brightnessctl"
        tool.write_text(f'#!/bin/sh\ncase "$*" in *max) echo {levels};; *) echo "$*";; esac\n')
        tool.chmod(tool.stat().st_mode | stat.S_IXUSR)
        env = {**os.environ, "PATH": f"{self.home}:{os.environ['PATH']}"}
        return subprocess.run([str(ROOT / "bin/plisse"), "brightness", what], env=env, capture_output=True, text=True, check=True).stdout.split()

    def test_never_reaches_zero(self):
        for levels, floor in ((7, 1), (100, 1), (255, 3), (19200, 192), (96000, 960)):
            for what in ("up", "down", "dim"):
                self.assertIn(f"-n{floor}", self.ask(what, levels), (levels, what))

    def test_slider_and_keys_share_curve_and_floor(self):
        """El deslizador (QML) y las teclas (sh) tienen que hablar de lo mismo."""
        qml = (ROOT / "shell/core/Brightness.qml").read_text(encoding="utf-8")
        self.assertIn("Math.ceil(max / 100)", qml)
        self.assertIn("Math.cbrt(", qml)
        self.assertIn("-e3", self.ask("down", 100))


class Capture(Home):
    """Con grim, slurp, wl-copy y quickshell de mentira: se mira qué se les pide y qué queda en disco."""

    def setUp(self):
        super().setUp()
        self.bin, self.log = self.home / "bin", self.home / "log"
        self.bin.mkdir()
        self.tool("grim", 'for last; do :; done; printf "\\211PNG\\r\\n\\032\\n\\0\\0\\0\\rIHDR\\0\\0\\002\\200\\0\\0\\001\\150" > "$last"')
        self.tool("slurp", 'echo "10,20 300x200"')
        self.tool("wl-copy", "cat > /dev/null")
        self.tool("quickshell")

    def tool(self, name, body=""):
        path = self.bin / name
        path.write_text(f'#!/bin/sh\necho "{name} $*" >> "{self.log}"\n{body}\n')
        path.chmod(0o755)

    def shoot(self, what):
        env = {**os.environ, "PATH": f"{self.bin}:/usr/bin:/bin", "XDG_RUNTIME_DIR": str(self.home)}
        env.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
        return subprocess.run([str(ROOT / "bin/plisse"), "capture", what], env=env, capture_output=True, text=True, timeout=20)

    def test_saves_copies_and_tells(self):
        first, second = self.shoot("screen"), self.shoot("area")
        files = [Path(done.stdout.strip()) for done in (first, second)]
        self.assertTrue(all(f.is_file() and f.parent.name == "Capturas" for f in files), (first, second))
        self.assertNotEqual(*files)
        log = self.log.read_text(encoding="utf-8")
        self.assertIn("-g 10,20 300x200", log)
        self.assertEqual(log.count("wl-copy -t image/png"), 2)
        self.assertEqual(log.count("640 × 360"), 2)

    def test_cancelling_is_silent(self):
        self.tool("slurp", "echo 'selection cancelled' >&2; exit 1")
        done = self.shoot("area")
        self.assertEqual((done.returncode, done.stdout, done.stderr), (0, "", ""))
        self.assertNotIn("grim", self.log.read_text())
        self.assertNotIn("quickshell", self.log.read_text())

    def test_failures_are_shown(self):
        self.tool("grim", "echo 'sin permiso' >&2; exit 1")
        self.assertEqual(self.shoot("screen").returncode, 1)
        self.assertIn("call capture failed sin permiso", self.log.read_text())

    def test_names_never_collide(self):
        now = capture.datetime(2026, 1, 2, 3, 4, 5)
        names = []
        for _ in range(3):
            path = capture.target(now)
            path.touch()
            names.append(path.name)
        self.assertEqual(names, ["2026-01-02_03-04-05.png", "2026-01-02_03-04-05_2.png", "2026-01-02_03-04-05_3.png"])

    def test_windows_are_cut_to_their_screen(self):
        self.assertEqual(capture.clip((-50, 10, 200, 100), (0, 0, 1920, 1080)), (0, 10, 150, 100))
        self.assertIsNone(capture.clip((2000, 0, 100, 100), (0, 0, 1920, 1080)))


class Apps(Home):
    def setUp(self):
        super().setUp()
        self.system = self.home / "sistema"
        self.config = self.home / ".config"
        os.environ.update(XDG_DATA_DIRS=str(self.system), XDG_CONFIG_DIRS=str(self.home / "xdg"), XDG_CURRENT_DESKTOP="Hyprland", LANG="es_ES.UTF-8")
        self.addCleanup(apps.installed.cache_clear)
        self.app("zorro", "Zorro", "text/html;x-scheme-handler/http;x-scheme-handler/https;image/avif;", **{"Name[es]": "Zorro Web"})
        self.app("org.kde.dolphin", "Dolphin", "inode/directory;", "FileManager;", Exec="sh %u")
        self.app("code", "Code", "text/plain;inode/directory;", "TextEditor;")
        self.app("kitty-open", "kitty URL", "inode/directory;image/*;", "TerminalEmulator;", NoDisplay="true")
        self.app("kitty", "kitty", "", "TerminalEmulator;", **{"X-TerminalArgExec": "--"})
        self.app("foot", "Foot", "", "TerminalEmulator;", Exec="env A=1 sh")
        self.app("foot-server", "Foot Server", "", "TerminalEmulator;", Exec="sh --server")
        self.app("fotos", "Fotos", "image/png;image/jpeg;")
        self.app("okular_pdf", "Okular", "application/pdf;", NoDisplay="true")
        self.app("org.kde.okular", "Okular", "application/x-okular;")

    def app(self, name, title, types, categories="", root=None, **more):
        folder = (root or self.system) / "applications"
        folder.mkdir(parents=True, exist_ok=True)
        rows = {"Type": "Application", "Name": title, "Exec": "sh %U", "Icon": name, "MimeType": types, "Categories": categories, **more}
        (folder / f"{name}.desktop").write_text("[Desktop Entry]\n" + "".join(f"{k}={v}\n" for k, v in rows.items()) + "[Desktop Action x]\nName=Otra\nExec=no\n")
        apps.installed.cache_clear()

    def row(self, role):
        return next(r for r in apps.catalogue() if r["id"] == role)

    def test_only_real_candidates_are_offered(self):
        offered = {r["id"]: [i["name"] for i in r["items"]] for r in apps.catalogue()}
        self.assertEqual(offered["browser"], ["Zorro Web"])
        self.assertEqual(offered["files"], ["Dolphin"])            # ni el editor ni el lanzador oculto de Kitty
        self.assertEqual(offered["terminal"], ["Foot", "kitty"])
        self.assertEqual(offered["pdf"], ["Okular"])                # oculta en los menús, pero abre PDF
        self.assertEqual(offered["mail"], [])

    def test_choice_lands_where_everyone_reads_it(self):
        listing = self.config / "mimeapps.list"
        listing.parent.mkdir(parents=True, exist_ok=True)
        listing.write_text("# mío\n[Added Associations]\nimage/png=raro.desktop;\n\n[Default Applications]\nimage/png=raro.desktop\nx-scheme-handler/tg=tg.desktop\n\n[Removed Associations]\nimage/jpeg=fotos.desktop;otro.desktop;\n")
        before = listing.read_text()
        self.assertEqual(self.row("images")["missing"], "raro.desktop")
        apps.choose("images", "fotos")
        text = listing.read_text()
        self.assertIn("# mío", text)
        self.assertIn("image/png=fotos.desktop\n", text)
        self.assertIn("image/jpeg=fotos.desktop\n", text)
        self.assertIn("image/jpeg=otro.desktop\n", text)           # ya no consta como descartada
        self.assertIn("x-scheme-handler/tg=tg.desktop", text)
        self.assertNotIn("image/gif", text)                         # no se le asigna lo que no sabe abrir
        self.assertEqual(self.row("images")["current"], "fotos.desktop")
        apps.detach()
        self.assertEqual(listing.read_text(), before)

    def test_later_changes_survive_the_undo(self):
        apps.choose("browser", "zorro")
        listing = self.config / "mimeapps.list"
        listing.write_text(listing.read_text().replace("text/html=zorro.desktop", "text/html=nuevo.desktop"))
        apps.detach()
        self.assertEqual(listing.read_text(), "[Default Applications]\ntext/html=nuevo.desktop\n")

    def test_a_file_for_this_desktop_wins(self):
        special = self.config / "hyprland-mimeapps.list"
        special.parent.mkdir(parents=True, exist_ok=True)
        special.write_text("[Default Applications]\nimage/png=zorro.desktop\n")
        apps.choose("images", "fotos")
        self.assertIn("image/png=fotos.desktop", special.read_text())
        self.assertEqual(self.row("images")["current"], "fotos.desktop")
        self.assertEqual(self.row("images")["apart"], [])

    def test_an_editor_takes_every_kind_of_text(self):
        apps.choose("text", "code")
        self.assertIn("application/json=code.desktop", (self.config / "mimeapps.list").read_text())
        with self.assertRaises(ValueError):
            apps.choose("pdf", "code")
        self.assertEqual(apps.choose("pdf", "okular").id, "okular_pdf.desktop")

    def test_terminal_reaches_hyprland_and_kde(self):
        kde = self.config / "kdeglobals"
        apps.sync()
        self.assertIn("TerminalService=kitty.desktop", kde.read_text())         # estaba vacío: se rellena
        apps.choose("terminal", "foot")
        generated = self.config / "hypr/plisse/generated/apps.lua"
        self.assertIn('plisse.terminal = "env A=1 sh"', generated.read_text())
        self.assertIn("TerminalService=foot.desktop", kde.read_text())
        self.assertEqual(apps.in_terminal(["htop", "-d", "5"]), ["env", "A=1", "sh", "-e", "htop", "-d", "5"])
        apps.detach()
        self.assertFalse(kde.exists())
        self.assertFalse((self.config / "mimeapps.list").exists())

    def test_someone_elses_kde_terminal_is_kept(self):
        kde = self.config / "kdeglobals"
        kde.parent.mkdir(parents=True, exist_ok=True)
        kde.write_text("[General]\nTerminalApplication=konsole\n")
        apps.sync()
        self.assertEqual(kde.read_text(), "[General]\nTerminalApplication=konsole\n")

    def test_user_lua_rules(self):
        lua = self.config / "hypr/user.lua"
        lua.parent.mkdir(parents=True, exist_ok=True)
        lua.write_text('-- plisse.files = "nada"\nplisse.terminal = "alacritty"\n')
        self.assertEqual(apps.pinned(), {"terminal": "alacritty"})
        self.assertEqual(self.row("terminal")["pinned"], "alacritty")

    def test_folders_go_to_dolphin_unless_chosen(self):
        apps.sync()
        self.assertEqual(self.row("files")["current"], "org.kde.dolphin.desktop")
        self.assertEqual(apps.reveal("/a/b.png"), ["sh", "/a"])
        self.assertIn('plisse.files = "sh"', (self.config / "hypr/plisse/generated/apps.lua").read_text())

    def test_chosen_folders_are_respected(self):
        listing = self.config / "mimeapps.list"
        listing.parent.mkdir(parents=True, exist_ok=True)
        listing.write_text("[Default Applications]\ninode/directory=ranger.desktop\n")
        apps.sync()
        self.assertEqual(listing.read_text(), "[Default Applications]\ninode/directory=ranger.desktop\n")

    def test_a_personal_entry_hides_the_system_one(self):
        self.app("fotos", "Fotos", "image/png;", root=self.home / ".local/share", Hidden="true")
        self.assertEqual(self.row("images")["items"], [])


class Icons(Home):
    def setUp(self):
        super().setUp()
        os.environ["XDG_DATA_DIRS"] = str(self.home / "sistema")
        self.addCleanup(icons.installed.cache_clear)
        self.theme("Plisse", places=("folder",), root=".local/share", FollowsColorScheme="true")
        self.theme("hicolor", places=("folder",))
        self.theme("Nube", places=("folder",), Inherits="Base")
        self.theme("Nube-Dark", places=("folder",), Inherits="Base")
        self.theme("Base", places=("utilities-terminal", "folder"))
        self.theme("Oculto", places=("folder",), Hidden="true")
        self.theme("Flecha", places=())

    def theme(self, name, places, root="sistema", **head):
        base = self.home / root / "icons" / name
        (base / "places").mkdir(parents=True)
        lines = ["[Icon Theme]", f"Name={name}", "Comment=x", f"Inherits={head.pop('Inherits', 'hicolor')}", *(f"{k}={v}" for k, v in head.items())]
        if places:
            lines += ["Directories=places", "", "[places]", "Size=48"]
        (base / "index.theme").write_text("\n".join(lines) + "\n")
        for icon in places:
            (base / "places" / f"{icon}.svg").write_text(f"<svg><!-- {name} --></svg>")
        icons.installed.cache_clear()

    def use(self, name, mode="dark", pleated=False, before=""):
        settings.put("appearance.icons", name)
        settings.put("appearance.pleatedFolders", pleated)
        return icons.active(settings.load(), mode, before)

    def test_variants_are_one_family_and_follow_the_mode(self):
        self.assertEqual(list(icons.families()), ["Plisse", "Base", "Nube"])        # ni cursores, ni ocultos, ni hicolor
        self.assertEqual(icons.family("nube-dark").id, "Nube")
        self.assertEqual((self.use("Nube", "dark"), self.use("Nube", "light")), ("Nube-Dark", "Nube"))

    def test_missing_theme_falls_back(self):
        self.assertEqual(self.use("YaNoEsta"), "Plisse")

    def test_samples_follow_inheritance(self):
        nube = icons.installed()["Nube"]
        self.assertIn("/Nube/", icons.find(nube, ("folder",)))
        self.assertIn("/Base/", icons.find(nube, ("utilities-terminal",)))
        self.assertEqual(icons.find(nube, ("no-existe",)), "")

    def test_pleated_folders_mix_and_clean_up(self):
        home = self.home / ".local/share/icons"
        self.assertEqual(self.use("Nube", pleated=True), "Plisse-Nube-Dark")
        self.assertIn("Inherits=Nube-Dark,", (home / "Plisse-Nube-Dark/index.theme").read_text())
        self.assertIn("Plisse", (home / "Plisse-Nube-Dark/places/folder.svg").read_text())
        icons.installed.cache_clear()
        self.assertNotIn("Plisse-Nube-Dark", icons.installed())                     # no aparece en el selector
        # La mezcla en uso sobrevive un cambio; la anterior, no. Y nada toca las carpetas originales.
        self.use("Nube", "light", pleated=True, before="Plisse-Nube-Dark")
        self.assertEqual(sorted(p.name for p in home.iterdir()), ["Plisse", "Plisse-Nube", "Plisse-Nube-Dark"])
        (home / "Plisse-mia").mkdir()
        icons.detach()
        self.assertEqual(sorted(p.name for p in home.iterdir()), ["Plisse", "Plisse-mia"])
        self.assertTrue((home / "Plisse/places/folder.svg").is_file())

    def test_dolphin_is_told_to_repaint(self):
        """Dolphin solo vacía su caché de iconos si cambia la paleta: tiene que variar en cada cambio, y solo entonces."""
        base = "10,20,30"
        first = kde._twin(base, base, True)
        self.assertNotEqual(first, base)
        self.assertEqual(kde._twin(base, first, True), base)
        self.assertEqual(kde._twin(base, first, False), first)
        self.assertEqual(kde._twin(base, "1,2,3", False), base)


class Library(Home):
    def test_scan_survives_broken_files(self):
        folder = self.home / "Fondos con espacios"
        (folder / "Viaje").mkdir(parents=True)
        Image.new("RGB", (320, 200), "#b8788a").save(folder / "rosa.png")
        Image.new("RGB", (400, 640), "#446677").save(folder / "Viaje" / "mar.jpg")
        (folder / "rota.jpg").write_bytes(b"esto no es una imagen")
        (folder / "nota.txt").write_text("nada")
        settings.put("wallpapers.directories", [str(folder)])
        settings.put("wallpapers.bundled", False)
        index = library.scan()
        self.assertEqual({i["name"] for i in index["items"]}, {"Rosa", "Mar"})
        self.assertEqual([Path(r["path"]).name for r in index["rejected"]], ["rota.jpg"])
        self.assertEqual({i["collection"] for i in index["items"] if i["name"] == "Mar"}, {"Viaje"})
        self.assertEqual(library.scan()["fresh"], 0)
        library.select(folder / "rosa.png")
        with self.assertRaises(ValueError):
            library.select(folder / "no-existe.png")
        self.assertEqual(library.current()["name"], "Rosa")
        self.assertEqual(library.step("next"), folder / "Viaje" / "mar.jpg")
        self.assertEqual(library.step("prev"), folder / "Viaje" / "mar.jpg")

    def test_wallpaper_from_outside_keeps_its_files(self):
        settings.put("wallpapers.bundled", False)
        Image.new("RGB", (640, 400), "#446677").save(self.home / "suelta.bmp")
        chosen = library.select(self.home / "suelta.bmp")
        library.scan()
        for key in ("render", "preview"):
            self.assertTrue(Path(chosen[key]).exists(), key)

    def test_passing_failures_are_retried(self):
        folder = self.home / "Fondos"
        folder.mkdir()
        Image.new("RGB", (640, 400), "#b8788a").save(folder / "a.jpg")
        settings.put("wallpapers.directories", [str(folder)])
        settings.put("wallpapers.bundled", False)
        full = OSError(28, "No queda espacio", str(self.home))
        with mock.patch.object(Image.Image, "save", side_effect=full):
            self.assertIn("No queda espacio", library.scan()["rejected"][0]["reason"])
        self.assertEqual((len(library.scan()["items"]), library.scan()["rejected"]), (1, []))


if __name__ == "__main__":
    unittest.main()
