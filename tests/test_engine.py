"""Motor: color, ajustes, INI de KDE, pantallas, portapapeles y biblioteca. No necesita sesión gráfica."""

import io
import json
import os
import random
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "lib"))

from PIL import Image

from plisse import clipboard, display, library, settings
from plisse.color import extract, palette, presets
from plisse.targets import ini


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
