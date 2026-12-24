"""Motor: color, ajustes, INI de KDE, pantallas, portapapeles y biblioteca. No necesita sesión gráfica."""

import io
import json
import os
import random
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "lib"))

from PIL import Image

from plisse import apps, capture, cli, clipboard, ddc, display, doctor, drm, energy, files, icons, library, link, paths, perf, portal, settings, shell, sound, theme, touchpad
from plisse.color import extract, palette, presets
from plisse.targets import gtk, ini, kde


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


class Sounds(Home):
    """El tema de sonido se presta a los demás programas y se devuelve lo que hubiera."""

    def setUp(self):
        super().setUp()
        self.theme, self.kde = theme.describe(), self.home / ".config/kdeglobals"
        self.kde.parent.mkdir(parents=True)
        self.kde.write_text("[Sounds]\nTheme=ocean\n")
        for patch in (mock.patch.object(kde, "_notify"), mock.patch.object(icons, "detach")):
            patch.start()
            self.addCleanup(patch.stop)

    def worn(self):
        return ini.read(self.kde.read_text(), {"[Sounds]": {"Theme": None}})["[Sounds]"]["Theme"]

    def test_an_older_memory_learns_the_sound_before_changing_it(self):
        # La de una versión sin sonidos: lo que ya apuntó no se toca, y lo que falta se apunta ahora.
        paths.write(kde._memory(), json.dumps({"[Icons]": {"Theme": "Papirus"}}))
        kde.apply(self.theme, settings.load())
        self.assertEqual(self.worn(), "Plisse")
        kde.apply(self.theme, settings.load())
        before = json.loads(kde._memory().read_text())
        self.assertEqual((before["[Sounds]"]["Theme"], before["[Icons]"]["Theme"]), ("ocean", "Papirus"))
        kde.detach()
        self.assertEqual(self.worn(), "ocean")

    def test_turned_off_it_leaves_the_choice_to_you(self):
        kde.apply(self.theme, settings.load())
        settings.put("sounds.programs", False)
        kde.apply(self.theme, settings.load())
        self.assertEqual(self.worn(), "ocean")
        self.kde.write_text(self.kde.read_text().replace("Theme=ocean", "Theme=mio"))
        kde.apply(self.theme, settings.load())
        self.assertEqual(self.worn(), "mio")

    def test_gtk_is_asked_once_and_restored(self):
        said = []
        def answer(*args):
            said.append(args)
            return "'freedesktop'"
        with mock.patch.object(gtk, "_gsettings", answer), mock.patch.object(gtk.shutil, "which", return_value="/usr/bin/gsettings"):
            gtk._sounds(settings.load())
            gtk._sounds(settings.load())
            self.assertEqual(said, [("get", *gtk.SOUNDS), ("set", *gtk.SOUNDS, "Plisse")])
            settings.put("sounds.programs", False)
            gtk._sounds(settings.load())
            self.assertEqual(said[-1], ("set", *gtk.SOUNDS, "'freedesktop'"))

    def test_the_volume_is_a_percentage(self):
        for wrong in (0, 101, True, "80"):
            with self.assertRaises(ValueError):
                settings.put("sounds.volume", wrong)
        self.assertEqual(settings.put("sounds.volume", 35)["sounds"]["volume"], 35)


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


class Startup(Home):
    """El arranque ligero no puede cambiar lo que hace la orden."""

    def test_every_command_is_known_to_the_short_path(self) -> None:
        full = next(a for a in cli.parser("")._actions if a.dest == "cmd").choices
        self.assertEqual(set(full), set(cli.COMMANDS))
        for name in cli.COMMANDS:
            alone = next(a for a in cli.parser(name)._actions if a.dest == "cmd").choices
            self.assertEqual(alone[name].format_help(), full[name].format_help(), name)

    def test_clipboard_direct_entry_matches_the_long_one(self) -> None:
        for call in (lambda *a: clipboard.main(list(a)), lambda *a: cli.main(["clip", *a])):
            with mock.patch.object(clipboard, "run", return_value=0) as run:
                self.assertEqual(call("copy", "7"), 0)
                run.assert_called_once_with("copy", "7")

    def test_fixed_palettes_are_built_once_per_version(self) -> None:
        first = theme.describe(settings.load())
        theme.palette_file().parent.mkdir(parents=True, exist_ok=True)
        theme.palette_file().write_text(json.dumps(first))
        with mock.patch.object(theme.palette, "build", side_effect=AssertionError("no debía recalcular")):
            self.assertEqual(theme.house_palettes(), first["presets"])
        theme.palette_file().write_text(json.dumps({**first, "version": "0.0.1", "presets": []}))
        self.assertEqual(theme.house_palettes(), first["presets"])

    def test_reading_settings(self) -> None:
        self.assertEqual(settings.get("appearance.motion"), "full")
        self.assertEqual(settings.get("appearance")["motion"], "full")
        for wrong in ("nada", "nada.nada", "appearance.nada"):
            with self.assertRaisesRegex(KeyError, "no existe el ajuste"):
                settings.get(wrong)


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

    # Lo que responde Hyprland: `vrr` es si está encendida ahora, no lo que se eligió.
    def seen(self, live=False, capable=True, name="DP-1", **over):
        details = {} if capable is None else {"hardwareDetails": {"vrrCapable": capable}}
        raw = {"id": 0, "name": name, "make": "ASRock", "model": "Prueba", "width": 1920, "height": 1080, "refreshRate": 120.0, "x": 0, "y": 0,
               "scale": 1.0, "transform": 0, "availableModes": ["1920x1080@120.00Hz"], "vrr": live, **details, **over}
        with mock.patch.object(display.hypr, "query", return_value=[raw]):
            return display.layout()[0]

    def test_variable_refresh_keeps_what_was_chosen(self):
        self.assertEqual(self.seen()["vrr"], 0)
        self.assertEqual(self.seen(live=True)["vrr"], 1)            # la encendió otra regla: se refleja
        for mode in (1, 2, 0):
            display.save([screen(vrr=mode), screen("HDMI-A-1", x=2560, vrr=1)])
            now = self.seen()
            self.assertEqual((now["vrr"], now["vrrLive"], now["vrrRefusal"]), (mode, False, ""))
            self.assertEqual(display.parse(json.dumps([now]))[0]["vrr"], mode)

    def test_a_trial_shows_its_own_variable_refresh(self):
        display.save([screen(vrr=2)])
        with mock.patch.object(display, "trial", return_value={"wanted": [screen(vrr=1)]}):
            self.assertEqual(self.seen()["vrr"], 1)
        self.assertEqual(self.seen()["vrr"], 2)                     # lo que se restaura si nadie confirma

    def test_only_changing_variable_refresh_is_a_new_rule_for_hyprland(self):
        marks = [display.rule(screen(vrr=v)).split("max_avg_luminance = ")[1].split(" ")[0].rstrip(",") for v in range(4)]
        self.assertEqual(len({*marks, "-1"}), 5)                    # distintos entre sí y del valor de fábrica
        self.assertTrue(all(int(m) < 0 for m in marks))             # negativos: no fijan ningún brillo

    def test_says_why_there_is_no_variable_refresh(self):
        root = self.home / "raiz"
        def gpu(vendor):
            card = root / "sys/class/drm"
            (card / "card1/device").mkdir(parents=True, exist_ok=True)
            (card / "card1/device/vendor").write_text(vendor + "\n")
            (card / "card1-HDMI-A-1").mkdir(exist_ok=True)
            (card / "card1-DP-1").mkdir(exist_ok=True)
        with mock.patch.dict(os.environ, PLISSE_SYSROOT=str(root)):
            for vendor, word in (("0x8086", "Intel"), ("0x10de", "NVIDIA"), ("0x1002", "FreeSync")):
                gpu(vendor)
                self.assertIn(word, self.seen(capable=False, name="HDMI-A-1")["vrrRefusal"])
                self.assertIn("FreeSync", self.seen(capable=False)["vrrRefusal"])
        # Antes de la 0.57 Hyprland no lo decía: solo se sabe si se pide siempre y no se enciende.
        self.assertEqual(self.seen(capable=None)["vrrRefusal"], "")
        display.save([screen(vrr=1)])
        self.assertNotEqual(self.seen(capable=None)["vrrRefusal"], "")
        self.assertEqual(self.seen(live=True, capable=None)["vrrRefusal"], "")

    def test_doctor_tells_it_without_calling_it_a_fault(self):
        plain = {"vrrLive": False, "vrrRefusal": "", "bitdepthLive": 8, "rangeLive": "auto", "rangeRefusal": ""}
        rows = [screen(**{**plain, "vrr": 2}), screen("HDMI-A-1", **{**plain, "vrr": 1, "vrrRefusal": "La pantalla no la anuncia.", "rangeLive": "", "rangeRefusal": "El controlador no lo ofrece."}),
                screen("eDP-1", **{**plain, "bitdepthLive": 10}), screen("DP-2", enabled=False)]
        lamps = [{"output": "DP-1", "value": 128, "max": 255}, {"output": "HDMI-A-1", "error": "setup", "why": "Falta el permiso."}]
        with mock.patch.object(display, "layout", return_value=rows), mock.patch.object(ddc, "survey", return_value=lamps) as asked:
            out = doctor._screens()
        asked.assert_called_once_with(["DP-1", "HDMI-A-1"])            # a la pantalla integrada no se le habla por el cable
        self.assertEqual([(c.ok, c.detail) for c in out], [
            (True, "a pantalla completa · apagada ahora"), (True, "8 bits · rango RGB automático"), (True, "50 %"),
            (True, "siempre · apagada ahora · La pantalla no la anuncia."), (True, "8 bits · rango RGB sin elegir · El controlador no lo ofrece."), (False, "Falta el permiso."),
            (True, "no · apagada ahora"), (True, "10 bits · rango RGB automático")])

    def test_the_rule_is_repeated_so_hyprland_decides_again(self):
        sent = []
        with mock.patch.object(display.hypr, "run", side_effect=sent.append), mock.patch.object(display, "_disarm", return_value={"before": [screen(vrr=1)]}), \
                mock.patch.object(display.time, "sleep"), mock.patch.object(display, "_announce"):
            display.revert()
        self.assertEqual(sent, [display.rule(screen(vrr=1))] * 2)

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

    def trimmed(self, sizes, room=100 << 20, mode="session"):
        """Qué imágenes se olvidan (los números bajan de la más nueva a la más antigua) si solo caben `room` bytes."""
        cfg = settings.load()
        cfg["clipboard"]["persist"] = mode
        clipboard.database(cfg).parent.mkdir(parents=True, exist_ok=True)
        with open(clipboard.database(cfg), "wb") as file:
            file.truncate(room + 1)             # hueco: no ocupa nada
        rows = "".join(f"{len(sizes) - i}\t{'una nota' if size is None else f'[[ binary data {size} png 3840x2160 ]]'}\n" for i, size in enumerate(sizes))
        gone = []

        def tool(*args, data=None, cfg=None):
            if args == ("list",):
                return rows.encode()
            gone.extend(int(n) for n in data.split())
            return b""
        with mock.patch.object(clipboard, "_cliphist", side_effect=tool), mock.patch.dict(clipboard.ALL_IMAGES, {mode: room}), \
                mock.patch.object(clipboard.os, "statvfs", return_value=mock.Mock(f_blocks=1 << 30, f_frsize=4096)):
            clipboard._trim(cfg)
        return gone

    def test_oldest_images_go_when_they_weigh_too_much(self):
        self.assertEqual(self.trimmed(["40 MiB", None, "40 MiB", "30 MiB", None, "512 KiB"]), [3, 1])
        self.assertEqual(self.trimmed(["40 MiB", "512 KiB", "40 MiB"]), [])
        self.assertEqual(self.trimmed(["4 MiB", "4 MiB"], room=1 << 20, mode="disk"), [1])      # la última se queda siempre

    def test_an_image_too_big_for_cliphist_is_not_an_error(self):
        self.assertFalse(clipboard.database().exists())
        self.assertEqual(self.store(b"\x89PNG", "image"), [b"\x89PNG"])

    def test_previews_do_not_pile_up(self):
        old, new = clipboard._thumbs() / "1", clipboard._thumbs() / "2"
        for file in (old, new):
            file.write_bytes(b"\x89PNG")
        os.utime(old, (0, 0))
        self.assertEqual(clipboard.entries(), [])
        self.assertEqual([f.name for f in clipboard._thumbs().iterdir()], ["2"])
        os.utime(new, (0, 0))
        with mock.patch.object(clipboard, "_cliphist", return_value=b"\x89PNG"):
            clipboard.show("2")                 # volver a mirarla la renueva
        clipboard._sweep(10)
        self.assertTrue(new.exists())


class Interface(Home):
    def start(self, *answers):
        with mock.patch.object(shell, "_qs", side_effect=[mock.Mock(returncode=c, stderr=e, stdout="") for c, e in answers]) as qs, \
                mock.patch.object(shell, "root", return_value=ROOT / "shell"), mock.patch.object(link, "wake_bluetooth"):
            shell.start()
        return [("--no-detailed-logs" in call.args) for call in qs.call_args_list]

    def test_starts_without_the_debug_log(self):
        self.assertEqual(self.start((0, "")), [True])
        self.assertEqual(self.start((109, "The following argument was not expected: --no-detailed-logs"), (0, "")), [True, False])
        with self.assertRaises(RuntimeError):
            self.start((1, "otra cosa"))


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

    def test_without_a_panel_the_keys_talk_to_the_monitor(self):
        tool = self.home / "brightnessctl"
        tool.write_text("#!/bin/sh\nexit 1\n")
        tool.chmod(0o755)
        env = {**os.environ, "PATH": f"{self.home}:{os.environ['PATH']}"}
        env.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
        done = subprocess.run([str(ROOT / "bin/plisse"), "brightness", "up"], env=env, capture_output=True, text=True, check=False)
        self.assertNotIn("no permite cambiar el brillo", done.stderr)
        self.assertIn("plisse: ", done.stderr)          # contesta plisse.ddc: aquí no hay Hyprland al que preguntar
        self.assertEqual(subprocess.run([str(ROOT / "bin/plisse"), "brightness", "dim"], env=env, capture_output=True, check=False).returncode, 1)


class Wire:
    """Un monitor de mentira al otro lado del cable. Comprueba las sumas como lo haría uno de verdad."""

    def __init__(self, level=57, top=100, code=0, deaf=0, garbled=0, stubborn=0):
        self.level, self.top, self.code = level, top, code
        self.deaf, self.garbled, self.stubborn = deaf, garbled, stubborn     # cuántas veces falla antes de obedecer
        self.sent, self.reply = [], b""

    def write(self, fd, data):
        self.sent.append(data)
        if self.deaf:
            self.deaf -= 1
            raise OSError(6, "sin respuesta")
        total = 0x6E
        for byte in data:
            total ^= byte
        assert total == 0, data
        if data[2] == 3:
            if self.stubborn:
                self.stubborn -= 1
            else:
                self.level = data[4] << 8 | data[5]
        elif data[2] == 1:
            body = bytes([0x6E, 0x88, 2, self.code, data[3], 0, self.top >> 8, self.top & 255, self.level >> 8, self.level & 255])
            total = 0x50
            for byte in body:
                total ^= byte
            self.reply = body + bytes([total ^ bool(self.garbled)])
            self.garbled = max(0, self.garbled - 1)
        return len(data)

    def read(self, fd, size):
        return self.reply[:size]


class Cable(Home):
    def monitor(self, wire):
        for name, action in (("write", wire.write), ("read", wire.read)):
            patch = mock.patch.object(ddc.os, name, side_effect=action)
            patch.start()
            self.addCleanup(patch.stop)
        patch = mock.patch.object(ddc.time, "sleep")
        patch.start()
        self.addCleanup(patch.stop)
        monitor = ddc.Monitor("HDMI-A-1")
        monitor.fd = 99
        self.addCleanup(setattr, monitor, "fd", -1)
        return monitor

    def test_speaks_the_protocol(self):
        wire = Wire(level=300, top=1000)
        monitor = self.monitor(wire)
        self.assertEqual((monitor.read(), monitor.max), (300, 1000))
        monitor.write(513)
        self.assertEqual(wire.sent, [bytes.fromhex("51820110ac"), bytes.fromhex("51840310" + "0201ab")])
        self.assertEqual(wire.level, 513)

    def test_insists_when_the_monitor_stumbles(self):
        self.assertEqual(self.monitor(Wire(deaf=2)).read(), 57)
        self.assertEqual(self.monitor(Wire(garbled=3)).read(), 57)

    def test_says_why_it_cannot(self):
        for wire, why in ((Wire(deaf=9), "silent"), (Wire(code=1), "unsupported")):
            with self.assertRaisesRegex(ddc.Fault, why):
                self.monitor(wire).read()
        self.assertEqual(ddc.survey(["HDMI-A-1"])[0]["error"], "nobus")

    def ports(self):
        root = self.home / "raiz"
        os.environ["PLISSE_SYSROOT"] = str(root)
        self.addCleanup(os.environ.pop, "PLISSE_SYSROOT")
        drm_ = root / "sys/class/drm"
        for name in ("card0-HDMI-A-1", "card1-HDMI-A-1/ddc-destino", "card1-DP-1/drm_dp_aux0/i2c-7", "card1-DVI-D-1", "devices/i2c-4"):
            (drm_ / name).mkdir(parents=True)
        (drm_ / "card0-HDMI-A-1/status").write_text("disconnected\n")
        (drm_ / "card1-HDMI-A-1/status").write_text("connected\n")
        (drm_ / "card1-HDMI-A-1/ddc").symlink_to(drm_ / "devices/i2c-4")
        for number, name in ((9, "NVIDIA i2c adapter 1"), (3, "NVIDIA i2c adapter 0"), (1, "SMBus")):
            folder = root / f"sys/bus/i2c/devices/i2c-{number}"
            folder.mkdir(parents=True)
            (folder / "name").write_text(name + "\n")
        return root

    def test_finds_the_bus_of_each_output(self):
        self.ports()
        self.assertEqual(ddc.buses("HDMI-A-1"), [4])            # la conectada, aunque otra gráfica repita el nombre
        self.assertEqual(ddc.buses("DP-1"), [7])
        self.assertEqual(ddc.buses("DVI-D-1"), [3, 9])          # NVIDIA: habrá que reconocerlo por su ficha
        self.assertEqual(ddc.buses("../../etc"), [3, 9])
        self.assertEqual(drm.ports("../../etc"), [])

    def test_without_permission_it_says_what_to_do(self):
        self.ports()
        with self.assertRaisesRegex(ddc.Fault, "setup"):
            ddc.Monitor("HDMI-A-1").open()

    def test_only_the_last_value_matters(self):
        wire = Wire(stubborn=1)
        monitor, said, done = self.monitor(wire), [], threading.Event()
        worker = ddc._Worker("HDMI-A-1", lambda m: (said.append(m), done.set()))
        worker.monitor = monitor
        for value in range(60, 100):
            worker.put(value)
        worker.start()
        self.assertTrue(done.wait(3))
        # Cuarenta valores, un solo envío; como el monitor no hizo caso, se repite hasta que lo hace.
        self.assertEqual([d[5] for d in wire.sent if d[2] == 3], [99, 99])
        self.assertEqual(said, [{"output": "HDMI-A-1", "value": 99, "max": 100, "asked": 99}])

    def test_service_answers_and_leaves_with_the_shell(self):
        done = subprocess.run([str(ROOT / "bin/plisse"), "ddc", "serve", "HDMI-A-1", "DP-1"], input="HDMI-A-1 40\nnadie 3\n", timeout=20,
                              env={**os.environ, "PLISSE_SYSROOT": str(self.home)}, capture_output=True, text=True, check=True)
        rows = [json.loads(line) for line in done.stdout.splitlines()]
        self.assertEqual({(r["output"], r["error"]) for r in rows}, {("HDMI-A-1", "nobus"), ("DP-1", "nobus")})
        self.assertTrue(all(r["why"] for r in rows))

    def test_shell_and_engine_agree_on_what_is_external(self):
        qml = (ROOT / "shell/core/Brightness.qml").read_text(encoding="utf-8")
        names = re.search(r"filter\(s => !/\^\(([^)]+)\)/", qml)[1].split("|")
        self.assertFalse(any(ddc.external(f"{n}-1") for n in names))
        self.assertTrue(all(ddc.external(n) for n in ("HDMI-A-1", "DP-3", "DVI-D-1")))


class Colour(Home):
    def sheet(self, depth=0, version=4, deep=None):
        data = bytearray(128)
        data[19], data[20] = version, 0x80 | depth << 4
        if deep is None:
            return bytes(data)
        block = bytearray(128)
        body = bytes([0x03, 0x0C, 0x00, 0x10, 0x00, deep])
        block[0], block[2] = 2, 4 + 1 + len(body)
        block[4:4 + 1 + len(body)] = bytes([3 << 5 | len(body)]) + body
        return bytes(data + block)

    def test_reads_the_depth_the_monitor_declares(self):
        for want, sheet in ((True, self.sheet(3)), (False, self.sheet(2)), (None, self.sheet(0)), (None, self.sheet(3, version=3)),
                            (False, self.sheet(0, 3, deep=0)), (True, self.sheet(0, 3, deep=0x10)), (None, b""), (None, b"\0" * 128)):
            self.assertIs(drm.deep_colour(sheet), want)

    def seen(self, live="auto", refusal="", form="XRGB8888"):
        wide = {"name": "HDMI-A-1", "id": 0, "width": 1920, "height": 1080, "refreshRate": 120.0, "x": 0, "y": 0, "scale": 1.0, "transform": 0,
                "currentFormat": form, "availableModes": ["1920x1080@120.00Hz"]}
        with mock.patch.object(display.hypr, "query", return_value=[wide]), mock.patch.object(display.drm, "colour_range", return_value=live), \
                mock.patch.object(display, "_range_refusal", return_value=refusal):
            return display.layout()[0]

    def test_choice_survives_what_the_screen_does(self):
        display.save([screen("HDMI-A-1", bitdepth=10, range="limited")])
        now = self.seen()
        self.assertEqual((now["bitdepth"], now["bitdepthLive"], now["range"], now["rangeLive"]), (10, 8, "limited", "auto"))
        # Sin la pieza que lo cambia, lo elegido no puede estorbar a los demás ajustes.
        self.assertEqual(self.seen(refusal="falta")["range"], "auto")
        self.assertEqual(self.seen(live=None, refusal="no")["range"], "auto")

    def test_only_a_chosen_range_leaves_work_for_the_login(self):
        display.save([screen("HDMI-A-1")])
        self.assertNotIn("hyprland.start", display.saved_file().read_text())
        display.save([screen("HDMI-A-1", range="full"), screen("DP-1")])
        text = display.saved_file().read_text()
        self.assertIn("-- rango HDMI-A-1 full\n", text)
        self.assertEqual(text.count("hyprland.start"), 1)

    def order(self, live, wanted, code=0):
        done = mock.Mock(returncode=code, stderr="no se puede\n")
        with mock.patch.object(display.drm, "colour_range", return_value=live), mock.patch.object(display.subprocess, "run", return_value=done) as run:
            display._set_ranges([screen("HDMI-A-1", range=wanted)])
        return [c.args[0][-2:] for c in run.call_args_list]

    def test_asks_for_permission_only_to_change_something(self):
        self.assertEqual(self.order("auto", "auto"), [])
        self.assertEqual(self.order(None, "full"), [])
        self.assertEqual(self.order("auto", "full"), [["HDMI-A-1", "full"]])
        with self.assertRaisesRegex(display.hypr.HyprError, "no se puede"):
            self.order("auto", "full", code=1)

    def test_rejects_unknown_ranges(self):
        with self.assertRaises(ValueError):
            display.parse(json.dumps([screen("HDMI-A-1", range="full; rm")]))

    def test_the_administrator_order_checks_what_it_gets(self):
        for args, user in ((["../sda", "full"], "1000"), (["HDMI-A-1", "Automatic"], "1000"), (["HDMI-A-1", "full"], ""), (["HDMI-A-1"], "1000")):
            env = {"PATH": "/usr/bin", **({"PKEXEC_UID": user} if user else {})}
            done = subprocess.run([sys.executable, "-I", str(ROOT / "lib/plisse/drm.py"), *args], env=env, capture_output=True, text=True, check=False)
            self.assertEqual(done.returncode, 2, args)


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


class Link(Home):
    """Red y Bluetooth, con un equipo de mentira: su /sys y las órdenes del sistema."""

    NAMES = 'as 3 "org.freedesktop.DBus" ":1.4" "{}"'

    def setUp(self):
        super().setUp()
        self.sys = self.home / "raiz/sys/class"
        self.sys.mkdir(parents=True)
        os.environ["PLISSE_SYSROOT"] = str(self.home / "raiz")
        self.calls, self.inputs, self.answers = [], [], {}
        patch = mock.patch.object(link, "_run", self.answer)
        patch.start()
        self.addCleanup(patch.stop)

    def answer(self, *args, timeout=15, text=None):
        self.calls.append(" ".join(args))
        self.inputs.append(text)
        code, out, err = next((v() if callable(v) else v for k, v in self.answers.items() if k in self.calls[-1]), (0, "", ""))
        return subprocess.CompletedProcess(args, code, out, err)

    def switch(self, name, kind, soft=0, hard=0):
        folder = self.sys / "rfkill" / name
        folder.mkdir(parents=True, exist_ok=True)
        for key, value in {"type": kind, "soft": soft, "hard": hard}.items():
            (folder / key).write_text(f"{value}\n")

    def adapter(self):
        (self.sys / "bluetooth/hci0").mkdir(parents=True)
        (self.sys / "bluetooth/hci0:11").mkdir()        # una conexión, no un adaptador

    def test_colons_inside_a_name_survive(self):
        self.assertEqual(link.fields(r"yes:Casa\: ático\\:5180 MHz"), ["yes", "Casa: ático\\", "5180 MHz"])

    def test_status_tells_why_there_is_no_radio(self):
        self.switch("rfkill0", "bluetooth", soft=1)
        self.switch("rfkill1", "wlan", hard=1)
        self.answers["ListNames"] = (0, self.NAMES.format("net.connman.iwd"), "")
        now = link.status()
        self.assertEqual((now["network"]["ready"], now["network"]["other"]), (False, "iwd"))
        self.assertEqual((now["wifi"]["blocked"], now["bluetooth"]["blocked"], now["airplane"]), ("hard", "soft", True))
        self.assertTrue(now["bluetooth"]["card"], "bloqueado, el adaptador puede desaparecer: basta su interruptor")

    def test_a_computer_without_radios(self):
        now = link.status()
        self.assertEqual((now["wifi"]["card"], now["bluetooth"]["card"], now["airplane"], now["vpn"]), (False, False, False, []))

    def test_bluetooth_is_unblocked_and_powered(self):
        """El fallo original: bloqueado, la interfaz pedía encenderlo y nadie contestaba."""
        self.adapter()
        self.switch("rfkill0", "bluetooth", soft=1)
        self.answers["ListNames"] = (0, self.NAMES.format(link.BLUEZ), "")
        link.bluetooth(True)
        self.assertIn("rfkill unblock bluetooth", self.calls)
        self.assertFalse([c for c in self.calls if "systemctl" in c], "si ya está en marcha no se pide permiso")
        self.assertTrue(self.calls[-1].endswith("/org/bluez/hci0 org.bluez.Adapter1 Powered b true"))

    def block(self, action):
        """Hace de rfkill: aplica la última orden a los interruptores de mentira."""
        def act():
            kinds = self.calls[-1].split()[2:]
            for path in (self.sys / "rfkill").glob("rfkill*"):
                if kinds == ["all"] or (path / "type").read_text().strip() in kinds:
                    (path / "soft").write_text("1\n" if action == "block" else "0\n")
            return 0, "", ""
        return act

    def test_bluetooth_stays_off_after_a_restart(self):
        """BlueZ enciende todos los adaptadores al arrancar: apagado es bloqueado, que es lo que el sistema recuerda."""
        self.adapter()
        self.switch("rfkill0", "bluetooth")
        self.switch("rfkill1", "wlan")
        self.answers = {"ListNames": (0, self.NAMES.format(link.BLUEZ), ""), "rfkill block": self.block("block"), "rfkill unblock": self.block("unblock")}
        link.bluetooth(False)
        self.assertTrue(self.calls[-2].endswith("Powered b false"), "primero se despide de lo conectado")
        self.assertEqual(self.calls[-1], "rfkill block bluetooth")
        now = link.status()
        self.assertEqual((now["bluetooth"]["blocked"], now["bluetooth"]["off"], now["airplane"]), ("soft", True, False))

        # Si el sistema lo ha repuesto no se hace nada. Si no (con TLP se desactiva systemd-rfkill), se vuelve a bloquear.
        self.calls.clear()
        link.wake_bluetooth()
        self.assertFalse([c for c in self.calls if "rfkill" in c])
        self.switch("rfkill0", "bluetooth")
        link.wake_bluetooth()
        self.assertEqual([c for c in self.calls if "rfkill" in c], ["rfkill block bluetooth"])

        link.bluetooth(True)
        self.assertFalse(link.status()["bluetooth"]["off"])
        self.calls.clear()
        link.wake_bluetooth()
        self.assertFalse([c for c in self.calls if "rfkill" in c])

    def test_airplane_mode_respects_a_bluetooth_already_off(self):
        self.adapter()
        self.switch("rfkill0", "bluetooth")
        self.switch("rfkill1", "wlan")
        self.answers = {"rfkill block": self.block("block"), "rfkill unblock": self.block("unblock")}
        link.bluetooth(False)
        self.switch("rfkill1", "wlan", soft=1)
        self.assertFalse(link.status()["airplane"], "tener las dos radios apagadas no es el modo avión")
        link.airplane(True)
        self.assertTrue(link.status()["airplane"])
        link.airplane(False)
        now = link.status()
        self.assertEqual((now["airplane"], now["wifi"]["blocked"], now["bluetooth"]["blocked"]), (False, "", "soft"))
        # Lo enciende otro programa: deja de estar apagado a propósito.
        self.switch("rfkill0", "bluetooth")
        self.assertFalse(link.status()["bluetooth"]["off"])
        link.airplane(True)
        link.airplane(False)
        self.assertEqual(link.status()["bluetooth"]["blocked"], "")

    def test_bluetooth_turns_off_even_if_the_service_does_not_answer(self):
        self.adapter()
        self.switch("rfkill0", "bluetooth")
        self.answers["busctl"] = (124, "", "no responde")
        link.bluetooth(False)
        self.assertEqual(self.calls[-1], "rfkill block bluetooth")

    def test_bluetooth_physical_switch_is_explained(self):
        self.adapter()
        self.switch("rfkill0", "bluetooth", hard=1)
        with self.assertRaisesRegex(RuntimeError, "interruptor o una tecla"):
            link.bluetooth(True)
        self.assertEqual(self.calls, [])

    def test_bluetooth_service_is_enabled_once(self):
        self.adapter()
        self.answers["ListNames"] = (0, self.NAMES.format("org.otro"), "")
        self.answers["systemctl"] = (1, "", "sin permiso")
        with mock.patch.object(link.Path, "exists", return_value=True), self.assertRaisesRegex(RuntimeError, "no se ha dado permiso"):
            link.bluetooth(True)
        self.assertEqual([c for c in self.calls if "systemctl" in c], ["systemctl enable --now bluetooth.service"])

    def test_shell_start_leaves_other_computers_alone(self):
        link.wake_bluetooth()
        self.assertEqual(self.calls, [])
        self.adapter()
        link.wake_bluetooth()
        self.assertEqual(len(self.calls), 1)

    def test_hidden_network_keeps_the_password_out_of_sight(self):
        tries = iter([(4, "", "Error: Secrets were required"), (0, "", "")])
        made = iter(["u-1", "u-2"])
        self.answers = {"connection add": lambda: (0, f"Connection 'Secreta' ({next(made)}) successfully added.", ""), "connection up": lambda: next(tries)}
        link.hidden("Secreta", "escondida99")
        self.assertFalse([c for c in self.calls if "escondida99" in c])
        self.assertIn("802-11-wireless-security.psk:escondida99\n", self.inputs)
        self.assertEqual([c for c in self.calls if "delete" in c], ["nmcli connection delete u-1"], "el intento fallido no se queda guardado")
        self.assertIn("sae", [c for c in self.calls if "connection add" in c][1])

    def test_hidden_network_that_is_not_there(self):
        self.answers = {"connection add": (0, "Connection 'X' (u-9) successfully added.", ""), "connection up": (4, "", "The Wi-Fi network could not be found")}
        with self.assertRaisesRegex(RuntimeError, "No se ha encontrado"):
            link.hidden("X", "")
        self.assertIn("nmcli connection delete u-9", self.calls)

    def test_profiles_are_told_apart(self):
        self.answers["connection show"] = (0, "a:802-11-wireless:yes:Casa\nb:wireguard:no:Oficina\\: norte\nc:vpn:yes:Uni\n", "")
        found = link.profiles()
        self.assertEqual(found["vpn"], [{"id": "b", "name": "Oficina: norte", "on": False}, {"id": "c", "name": "Uni", "on": True}])
        self.assertEqual(found["saved"], [{"id": "a", "name": "Casa"}])
        with self.assertRaises(ValueError):
            link.forget("b")
        link.forget("a")
        self.assertEqual([c for c in self.calls if "delete" in c], ["nmcli connection delete a"], "solo se olvidan redes Wi-Fi")


class Touchpad(Home):
    def setUp(self):
        super().setUp()
        self.lua = self.home / ".config/hypr/user.lua"
        self.lua.parent.mkdir(parents=True)
        self.made = self.home / ".config/hypr/plisse/generated/touchpad.lua"

    def test_choices_are_kept_and_applied_live(self):
        sent = []
        with mock.patch.object(touchpad.hypr, "available", return_value=True), mock.patch.object(touchpad.hypr, "run", sent.append):
            touchpad.choose("scroll", "edge")
            touchpad.choose("natural", False)
        self.assertEqual(settings.get("touchpad"), {"scroll": "edge", "natural": False})
        self.assertIn('scroll_method = "edge", touchpad = { natural_scroll = false }', self.made.read_text())
        self.assertIn(sent[-1].strip(), self.made.read_text())
        touchpad.choose("scroll", "fingers")
        self.assertIn('scroll_method = "2fg"', self.made.read_text())        # Hyprland rechaza el valor vacío
        with self.assertRaises(ValueError):
            touchpad.choose("scroll", "codo")

    def test_user_lua_rules(self):
        self.lua.write_text('hl.config({ input = { natural_scroll = true, -- el del ratón\n  -- scroll_method = "edge",\n } })\n')
        self.assertEqual(touchpad.pinned(), [])
        self.lua.write_text("hl.config({ input = { touchpad = { tap_to_click = false, natural_scroll = false } } })\n")
        self.assertEqual(touchpad.pinned(), ["natural"])
        with self.assertRaisesRegex(RuntimeError, "user.lua"):
            touchpad.choose("natural", True)
        sent = []
        with mock.patch.object(touchpad.hypr, "available", return_value=True), mock.patch.object(touchpad.hypr, "run", sent.append):
            touchpad.choose("scroll", "edge")
        self.assertEqual(sent, ['hl.config({ input = { scroll_method = "edge" } })\n'])     # lo tuyo ni se toca

    def test_only_touchpads_count(self):
        pads = self.home / "input"
        real = Path

        def device(name, properties, keys):
            (pads / name / "capabilities").mkdir(parents=True)
            (pads / name / "properties").write_text(properties + "\n")
            (pads / name / "capabilities/key").write_text(keys + "\n")

        with mock.patch.object(touchpad, "Path", lambda p: real(str(p).replace("/sys/class/input", str(pads)))):
            self.assertFalse(touchpad.present())
            device("input1", "0", "1f0000 0 0 0 0")                 # ratón
            device("input2", "2", "400 0 0 0 0 0")                  # pantalla táctil
            device("input3", "1", "1c03 0 0 0 0 0")                 # tableta con lápiz
            self.assertFalse(touchpad.present())
            device("input4", "5", "e520 10000 0 0 0 0")
            self.assertTrue(touchpad.present())


class Files(Home):
    """El selector de archivos, sin D-Bus ni interfaz: lo que se pide, lo que se enseña y lo que se devuelve."""

    def setUp(self):
        super().setUp()
        self.desk = self.home / "Fotos"
        for name in ("foto 10.jpg", "foto 9.jpg", "Ábaco.png", "notas.txt", ".oculto.jpg", "sin extensión"):
            self.put(name)
        Image.new("RGB", (900, 600), "#446677").save(self.desk / "foto 9.jpg")
        self.put("viaje/lisboa/foto del río.jpg")
        (self.desk / "Zeta").mkdir()
        self.told, self.end, self.jobs = [], [], []
        self.bell = threading.Event()

    def put(self, name, text="x"):
        path = self.desk / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text)
        return str(path)

    def ask(self, mode="open", **more):
        def post(work, *args):
            self.jobs.append((work, args))
            self.bell.set()
        dialog = portal.Dialog({"mode": mode, "folder": str(self.desk), **more}, self.told.append, post, lambda *end: self.end.append(end))
        self.wait("folder")
        return dialog

    def wait(self, kind):
        """Hace de bucle principal hasta que llega un mensaje de esa clase, y lo devuelve."""
        for _ in range(500):
            while self.jobs:
                work, args = self.jobs.pop(0)
                work(*args)
            if found := next((m for m in self.told if kind in m), None):
                self.told.remove(found)
                return found[kind]
            self.bell.wait(0.01)
            self.bell.clear()
        self.fail(f"no ha llegado {kind}")

    def names(self, rows):
        return [r["n"] for r in rows["entries"]]

    def test_order_and_filters(self):
        rows = files.listing(str(self.desk))
        self.assertEqual(self.names(rows), ["viaje", "Zeta", "Ábaco.png", "foto 9.jpg", "foto 10.jpg", "notas.txt", "sin extensión"])
        with mock.patch.object(files, "mime", lambda n: {"jpg": "image/jpeg", "png": "image/png", "txt": "text/plain"}.get(n.lower().rpartition(".")[2], "")):
            for rules in ([(1, "image/*")], [(0, "*.[jJ][pP][gG]"), (0, "*.PNG")]):
                only = files.Filter("Imágenes", rules)
                self.assertTrue(only.pictures)
                seen = files.listing(str(self.desk), only=only)
                self.assertEqual((self.names(seen), seen["rest"]), (["viaje", "Zeta", "Ábaco.png", "foto 9.jpg", "foto 10.jpg"], 2))
            self.assertEqual(files.Filter("PNG", [(0, "*.png")]).rename("mar.jpg"), "mar.png")
            self.assertEqual(files.Filter("Todo", [(0, "*")]).rename("mar.jpg"), "mar.jpg")
        self.assertEqual(self.names(files.listing(str(self.desk), dirs=True)), ["viaje", "Zeta"])
        self.assertIn(".oculto.jpg", self.names(files.listing(str(self.desk), hidden=True)))
        self.assertTrue(files.listing(str(self.desk / "nada"))["error"])

    def test_search_ignores_accents_and_goes_down(self):
        found = list(files.find(str(self.desk), "rio FOTO"))
        self.assertEqual([f["p"] for f in found], [str(self.desk / "viaje/lisboa/foto del río.jpg")])

    def test_names_that_are_not_text_survive_the_trip(self):
        raw = os.fsencode(self.desk) + b"/caf\xe9 #1.txt"
        with open(raw, "wb"):
            pass
        name = next(r["n"] for r in files.listing(str(self.desk))["entries"] if r["n"].startswith("caf"))
        json.dumps(name).encode()
        self.assertEqual(os.fsencode(files.real(str(self.desk / name))), raw)
        self.assertTrue(files.uri(os.fsdecode(raw)).endswith("/caf%E9%20%231.txt"))
        self.assertEqual(files.local(files.uri(os.fsdecode(raw))), os.fsdecode(raw))

    def test_opening(self):
        one, two = str(self.desk / "foto 9.jpg"), str(self.desk / "foto 10.jpg")
        dialog = self.ask(multiple=True, choices=[{"id": "ro", "label": "Solo lectura", "options": [], "value": "false"}])
        dialog.heard({"accept": [one, str(self.desk / "borrada.jpg")]})
        self.assertIn("borrada.jpg", self.wait("oops"))
        dialog.heard({"accept": [one, two], "choices": {"ro": "true", "otra": "x"}})
        self.assertEqual(self.end, [(0, {"paths": [one, two], "filter": 0, "choices": {"ro": "true"}})])
        dialog.heard({"cancel": True})
        self.assertEqual(len(self.end), 1, "se contesta una sola vez")
        self.end.clear()
        dialog = self.ask()
        dialog.heard({"accept": [str(self.desk / "viaje")]})
        self.assertEqual(self.wait("folder")["path"], str(self.desk / "viaje"), "una carpeta se abre, no se devuelve")
        dialog.heard({"cancel": True})
        self.assertEqual(self.end, [(1, {})])

    def test_saving_asks_before_replacing(self):
        dialog = self.ask("save", name="notas.txt")
        dialog.heard({"accept": [], "name": "notas.txt"})
        self.assertEqual((self.wait("confirm"), self.end), ("notas.txt", []))
        for bad in ("", "..", "x" * 300):
            dialog.heard({"accept": [], "name": bad})
            self.assertTrue(self.wait("oops"))
        dialog.heard({"accept": [], "name": "notas.txt", "sure": True})
        self.assertEqual(self.end[0][1]["paths"], [str(self.desk / "notas.txt")])
        self.end.clear()
        self.ask("files", names=["notas.txt", "notas.txt", "../fuera.txt"]).heard({"accept": []})
        self.assertEqual([os.path.relpath(p, self.desk) for p in self.end[0][1]["paths"]], ["notas (1).txt", "notas (2).txt", "fuera.txt"])

    def test_it_remembers_where_it_was(self):
        self.ask("folder").heard({"accept": [str(self.desk / "Zeta")]})
        self.assertEqual(self.end[0][1]["paths"], [str(self.desk / "Zeta")])
        portal.Dialog({"mode": "folder", "folder": "/no/existe"}, self.told.append, lambda f, *a: self.jobs.append((f, a)), lambda *e: None)
        self.assertEqual(self.wait("folder")["path"], str(self.desk / "Zeta"))
        # Un archivo de memoria estropeado no impide abrir nada.
        portal.Memory().file.write_text('{"sort": 3, "last": [], "tiles": "sí"}')
        self.assertEqual(portal.Memory().data, portal.Memory.DEFAULTS)

    def test_thumbnails_are_shared_with_dolphin(self):
        photo = str(self.desk / "foto 9.jpg")
        with mock.patch.object(files, "mime", lambda n: "image/jpeg"):
            file, measures = files.thumb(photo)
            self.assertEqual((measures, Path(file).parent), ("900 × 600", files.cache_folder() / "large"))
            with Image.open(file) as small:
                self.assertEqual(max(small.size), 256)
            before = os.stat(file).st_mtime_ns
            self.assertEqual(files.thumb(photo)[0], file)
            self.assertEqual(os.stat(file).st_mtime_ns, before, "no se hace dos veces")
            for when in range(1_700_000_000, 1_700_000_080):         # detrás de la fecha puede haber un byte que parezca otra cifra
                os.utime(photo, (when, when))
                made = files.thumb(photo)[0]
                self.assertEqual(files.cached(photo, os.stat(photo), 256), made)
            os.utime(photo, (1, 1))
            self.assertEqual(files.cached(photo, os.stat(photo), 256), "", "si la foto cambia, la miniatura ya no vale")
            self.assertEqual(files.thumb(self.put("rota.jpg")), ("", ""))


class Sound(Home):
    """Sonido, con un volcado de PipeWire inventado: una tarjeta con dos modos, dos salidas y una aplicación."""

    def setUp(self):
        super().setUp()
        thing = lambda id, kind, props, **params: {"id": id, "type": f"PipeWire:Interface:{kind}", "info": {"props": props, "params": params}}
        self.dump = [
            thing(40, "Device", {"media.class": "Audio/Device", "device.description": "Tarjeta interna", "device.api": "alsa"},
                  Profile=[{"index": 1}],
                  EnumProfile=[{"index": 0, "name": "off", "description": "Off"}, {"index": 1, "name": "hifi", "description": "Altavoces"}, {"index": 2, "name": "hdmi", "description": "HDMI", "available": "no"}],
                  Route=[{"index": 1, "direction": "Output", "device": 3}],
                  EnumRoute=[{"index": 1, "direction": "Output", "devices": [3], "description": "Altavoces"}, {"index": 2, "direction": "Output", "devices": [3], "description": "Auriculares", "available": "no"},
                             {"index": 4, "direction": "Input", "devices": [5], "description": "Micrófono"}]),
            thing(50, "Node", {"media.class": "Audio/Sink", "node.name": "salida.interna", "object.serial": 500, "device.id": 40, "card.profile.device": 3}),
            thing(51, "Node", {"media.class": "Audio/Sink", "node.name": "salida.usb", "object.serial": 510}),
            thing(60, "Node", {"media.class": "Stream/Output/Audio", "node.name": "Firefox", "object.serial": 600}),
            {"id": 31, "type": "PipeWire:Interface:Metadata", "props": {"metadata.name": "default"}, "metadata": [{"subject": 60, "key": "target.object", "type": "Spa:Id", "value": 510}]}]
        self.calls = []
        patch = mock.patch.object(sound, "_run", self.answer)
        patch.start()
        self.addCleanup(patch.stop)

    def answer(self, *args, timeout=8):
        self.calls.append(" ".join(args))
        return subprocess.CompletedProcess(args, 0, json.dumps(self.dump) if args[0] == "pw-dump" else "", "")

    def test_status_lists_what_can_be_chosen(self):
        now = sound.status()
        self.assertEqual([(m["name"], m["off"]) for m in now["cards"][0]["modes"]], [("Off", True), ("Altavoces", False)])     # HDMI, sin cable, no
        self.assertEqual(now["nodes"]["50"], {"card": 40, "port": 1, "ports": [{"index": 1, "name": "Altavoces", "plugged": True}, {"index": 2, "name": "Auriculares", "plugged": False}]})
        self.assertEqual(now["nodes"]["60"], {"target": "salida.usb"})

    def test_monitor_splits_updates_without_separator(self):
        text = json.dumps([{"id": 1, "x": ["]"]}], indent=2) + "\n" + json.dumps([{"id": 2}], indent=2) + "\n"
        self.assertEqual([[i["id"] for i in batch] for batch in sound.updates(io.StringIO(text))], [[1], [2]])

    def test_only_offered_changes_reach_the_card(self):
        sound.mode(40, 0)
        sound.port(50, 2)
        self.assertEqual([c for c in self.calls if c.startswith("wpctl")], ["wpctl set-profile 40 0", "wpctl set-route 50 2"])
        for wrong in (lambda: sound.mode(40, 2), lambda: sound.mode(9, 0), lambda: sound.port(50, 4), lambda: sound.port(51, 1)):
            self.assertRaises(ValueError, wrong)

    def test_an_application_moves_and_comes_back(self):
        sound.move(60, "salida.interna")
        sound.move(60, "auto")
        self.assertEqual([c for c in self.calls if c.startswith("pw-metadata")], ["pw-metadata 60 target.object 500 Spa:Id", "pw-metadata -d 60 target.object", "pw-metadata -d 60 target.node"])
        self.assertRaises(ValueError, sound.move, 60, "no.existe")

    def test_each_speaker_is_tested_alone(self):
        left, right = sound.tone("left"), sound.tone("right")
        channel = lambda raw, n: {raw[i + n * 2:i + n * 2 + 2] for i in range(0, len(raw), 4)}
        self.assertEqual(channel(left, 1), {b"\0\0"})
        self.assertEqual(channel(right, 0), {b"\0\0"})
        self.assertGreater(len(channel(left, 0)), 1000)


class Company(unittest.TestCase):
    def test_a_watcher_does_not_outlive_whoever_started_it(self):
        watcher = "import signal, time; from plisse.process import tie; tie(); print('listo', flush=True); time.sleep(30)"
        owner = f"import subprocess, sys, time; p = subprocess.Popen([sys.executable, '-c', {watcher!r}]); print(p.pid, flush=True); time.sleep(30)"
        with subprocess.Popen([sys.executable, "-c", owner], stdout=subprocess.PIPE, text=True, env={**os.environ, "PYTHONPATH": str(ROOT / "lib")}) as process:
            said = {process.stdout.readline().strip(), process.stdout.readline().strip()} - {"listo"}
            process.kill()                                      # de golpe: sin tiempo de despedirse
            # La salida es de los dos: solo se cierra cuando ya no queda ninguno.
            left = process.stdout.read()
        self.assertEqual((left, len(said)), ("", 1))


class Energy(Home):
    """Perfiles de energía, con un bus del sistema de mentira."""

    def setUp(self):
        super().setUp()
        os.environ["PLISSE_SYSROOT"] = str(self.home / "raiz")
        self.calls, self.running, self.active, self.rival, self.refusal = [], True, "balanced", "", ""
        self.kinds = ["power-saver", "balanced", "performance"]
        for where in (energy, link):
            patch = mock.patch.object(where, "_run", self.answer)
            patch.start()
            self.addCleanup(patch.stop)

    def provide(self, unit):
        path = self.home / "raiz/usr/share/dbus-1/system-services" / f"{energy.NAME}.service"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(f"[D-BUS Service]\nName={energy.NAME}\nExec=/bin/false\nUser=root\nSystemdService={unit}.service\n")

    def answer(self, *args, timeout=15, text=None):
        self.calls.append(" ".join(args))
        code, out, err = 0, "", ""
        if "ListNames" in args:
            out = f'as 2 "org.freedesktop.DBus" "{energy.NAME if self.running else ":1.7"}"'
        elif "StartServiceByName" in args:
            self.running = True
        elif "is-active" in args:
            out = "\n".join("active" if unit == self.rival else "inactive" for unit in energy.RIVALS)
            code = 0 if self.rival else 3
        elif "get-property" in args:
            rows = [{"Profile": {"type": "s", "data": k}, "CpuDriver": {"type": "s", "data": "amd_pstate"}, "Driver": {"type": "s", "data": "multiple"}} for k in self.kinds]
            out = "\n".join(json.dumps({"type": "?", "data": d}) for d in (self.active, rows, "", []))
        elif "set-property" in args:
            code, err = (1, self.refusal) if self.refusal else (0, "")
            self.active = self.active if code else args[-1]
        return subprocess.CompletedProcess(args, code, out, err)

    def test_tells_and_changes_the_profile(self):
        self.provide("power-profiles-daemon")
        now = energy.status()
        self.assertEqual((now["ready"], now["profile"], now["profiles"], now["driver"]), (True, "balanced", ["saver", "balanced", "performance"], "amd_pstate"))
        self.assertEqual([energy.choose(k) for k in ("performance", "next", "next")], ["performance", "saver", "balanced"])
        self.assertEqual([c.split()[-1] for c in self.calls if "set-property" in c], ["performance", "power-saver", "balanced"])

    def test_a_sleeping_service_is_woken(self):
        self.running = False
        self.provide("power-profiles-daemon")
        self.assertTrue(energy.status()["ready"])

    def test_whoever_is_in_charge_is_never_stopped(self):
        """Al arrancar, power-profiles-daemon detiene a TLP."""
        self.running, self.rival = False, "tlp"
        self.provide("power-profiles-daemon")
        now = energy.status()
        self.assertEqual((now["ready"], now["rival"]), (False, "TLP"))
        self.assertFalse([c for c in self.calls if "StartServiceByName" in c])
        self.assertIn("tlp-pd", energy.excuse(now))
        # tlp-pd ofrece lo mismo sin quitarle el sitio.
        self.provide("tlp-pd")
        self.assertTrue(energy.status()["ready"])

    def test_nobody_in_charge(self):
        self.running = False
        with self.assertRaisesRegex(RuntimeError, "pacman -S --needed power-profiles-daemon"):
            energy.choose("saver")

    def test_what_the_machine_lacks_or_forbids_is_said(self):
        self.provide("power-profiles-daemon")
        self.kinds.remove("performance")
        with self.assertRaisesRegex(RuntimeError, "no ofrece"):
            energy.choose("performance")
        self.assertEqual(energy.choose("next"), "saver")
        self.refusal = "Failed to set property: Access denied"
        with self.assertRaisesRegex(RuntimeError, "no deja"):
            energy.choose("balanced")
        self.assertEqual(self.active, "power-saver")


class Performance(Home):
    """Rendimiento, con un /proc y un /sys inventados."""

    def setUp(self):
        super().setUp()
        self.root = self.home / "raiz"
        os.environ["PLISSE_SYSROOT"] = str(self.root)

    def put(self, path, text):
        file = self.root / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(f"{text}\n")

    def test_processor_names_lose_the_noise(self):
        for raw, clean in {"12th Gen Intel(R) Core(TM) i7-1260P CPU @ 2.10GHz": "Intel Core i7-1260P", "AMD Ryzen 7 5800X 8-Core Processor": "AMD Ryzen 7 5800X",
                           "AMD Ryzen 7 7840U w/ Radeon 780M Graphics": "AMD Ryzen 7 7840U"}.items():
            self.assertEqual(perf.tidy(raw), clean)

    def test_cores_and_threads_are_told_apart(self):
        self.put("proc/cpuinfo", "\n\n".join(f"processor\t: {n}\nmodel name\t: Prueba\nphysical id\t: 0\ncore id\t\t: {n // 2}" for n in range(8)))
        facts = perf.cpu_facts()
        self.assertEqual((facts["name"], facts["cores"], facts["threads"]), ("Prueba", 4, 8))

    def test_temperature_prefers_the_processor_sensor(self):
        self.assertIsNone(perf.temperature())
        self.put("sys/class/thermal/thermal_zone0/type", "acpitz")
        self.put("sys/class/thermal/thermal_zone0/temp", 41000)
        self.assertEqual(perf.temperature(), 41)
        self.put("sys/class/hwmon/hwmon0/name", "nvme")
        self.put("sys/class/hwmon/hwmon0/temp1_input", 33000)
        self.put("sys/class/hwmon/hwmon1/name", "coretemp")
        for n, (label, value) in enumerate((("Core 0", 52000), ("Package id 0", 58000)), 1):
            self.put(f"sys/class/hwmon/hwmon1/temp{n}_label", label)
            self.put(f"sys/class/hwmon/hwmon1/temp{n}_input", value)
        self.assertEqual(perf.temperature(), 58)

    def test_a_sleeping_graphics_card_is_left_alone(self):
        for card, status in (("card0", "suspended"), ("card1", "active")):
            self.put(f"sys/class/drm/{card}/device/vendor", "0x1002")
            self.put(f"sys/class/drm/{card}/device/power/runtime_status", status)
            self.put(f"sys/class/drm/{card}/device/gpu_busy_percent", 37)
        self.put("sys/class/drm/card1-HDMI-A-1/status", "connected")
        self.assertEqual([(g["asleep"], g["use"]) for g in perf.Graphics().read()], [(False, 37), (True, None)])

    def test_intel_use_comes_from_the_time_awake(self):
        self.put("sys/class/drm/card0/device/vendor", "0x8086")
        self.put("sys/class/drm/card0/gt/gt0/rc6_residency_ms", 1000)
        cards = perf.Graphics()
        with mock.patch.object(perf.time, "monotonic", side_effect=[10.0, 12.0]):
            self.assertIsNone(cards.read()[0]["use"])           # con una sola lectura no se sabe
            self.put("sys/class/drm/card0/gt/gt0/rc6_residency_ms", 2500)
            self.assertEqual(cards.read()[0]["use"], 25)

    def test_nvidia_answers_through_its_library(self):
        self.put("sys/class/drm/card0/device/vendor", "0x10de")
        self.put("sys/class/drm/card0/device/power/runtime_status", "active")

        class Library:
            """Contesta a todo menos al consumo, como muchas gráficas de portátil."""
            def __getattr__(self, name):
                def call(*args):
                    out = getattr(args[-1], "_obj", None) if args else None
                    if name == "nvmlDeviceGetPowerUsage":
                        return 3
                    if name == "nvmlDeviceGetUtilizationRates":
                        out[0] = 42
                    elif name == "nvmlDeviceGetMemoryInfo":
                        out.total, out.used = 8 << 30, 2 << 30
                    elif name == "nvmlDeviceGetTemperature":
                        out.value = 61
                    elif name == "nvmlDeviceGetClockInfo":
                        out.value = 0
                    elif name == "nvmlDeviceGetName":
                        args[1].value = b"NVIDIA GeForce RTX 4060"
                    return 0
                return call
        with mock.patch.object(perf.ctypes, "CDLL", return_value=Library()) as opened:
            cards = perf.Graphics()
            card = cards.read()[0]
            cards.read()
        opened.assert_called_once()
        self.assertEqual([card[k] for k in ("name", "use", "memoryUsed", "memoryTotal", "temperature", "frequency", "watts")], ["GeForce RTX 4060", 42, 2 << 30, 8 << 30, 61, 0, None])
        json.dumps(card)

    def test_nvidia_without_its_library_says_so(self):
        self.put("sys/class/drm/card0/device/vendor", "0x10de")
        with mock.patch.object(perf.ctypes, "CDLL", side_effect=OSError):
            self.assertIsNone(perf.Graphics().read()[0]["use"])

    def test_no_graphics_reading_is_not_zero(self):
        self.put("sys/class/drm/card0/device/vendor", "0x1af4")
        self.assertIsNone(perf.Graphics().read()[0]["use"])

    def test_processes_of_one_application_add_up(self):
        def process(pid, comm, exe, ticks, pages, parent=1):
            self.put(f"proc/{pid}/stat", f"{pid} ({comm}) S {parent} " + "0 " * 9 + f"{ticks} 0 " + "0 " * 6 + f"{pid} 0 0")
            self.put(f"proc/{pid}/statm", f"9000 {pages} 1000 0 0 0 0")
            (self.root / f"proc/{pid}/exe").is_symlink() or (self.root / f"proc/{pid}/exe").symlink_to(exe)
        self.put("proc/stat", "cpu 1000 0 0 0 0 0 0 0 0 0")
        process(10, "firefox", "/usr/lib/firefox/firefox", 100, 3000)
        process(11, "Web Content) x", "/usr/lib/firefox/firefox", 50, 2000)
        process(12, "kitty", "/usr/bin/kitty", 5, 1500)
        process(13, "kworker/0:1", "/nada", 900, 0, parent=2)
        programs = perf.Programs()
        self.assertEqual(programs.read()["cpu"], [])
        self.put("proc/stat", "cpu 1200 0 0 0 0 0 0 0 0 0")
        process(10, "firefox", "/usr/lib/firefox/firefox", 130, 3000)
        process(11, "Web Content) x", "/usr/lib/firefox/firefox", 80, 2000)
        process(12, "kitty", "/usr/bin/kitty", 15, 1500)
        process(13, "kworker/0:1", "/nada", 990, 0, parent=2)
        now = programs.read()
        self.assertEqual(now["cpu"], [{"name": "firefox", "value": 30.0}, {"name": "kitty", "value": 5.0}])
        self.assertEqual([p["name"] for p in now["memory"]], ["firefox", "kitty"])
        self.assertEqual(now["memory"][0]["value"], 3000 * os.sysconf("SC_PAGE_SIZE"))

    def test_the_disk_remembers_who_used_it(self):
        def process(pid, name, read, written, cancelled=0):
            self.put(f"proc/{pid}/stat", f"{pid} ({name}) S 1 " + "0 " * 9 + "0 0 " + "0 " * 6 + f"{pid} 0 0")
            self.put(f"proc/{pid}/statm", "9000 3000 1000 0 0 0 0")
            self.put(f"proc/{pid}/io", f"rchar: 9\nwchar: 9\nread_bytes: {read}\nwrite_bytes: {written}\ncancelled_write_bytes: {cancelled}")

        def disk(sectors):
            # La partición y la capa cifrada repiten lo del disco: no se suman.
            self.put("proc/diskstats", "\n".join(f"259 {n} {name} 1 0 {sectors} 0 1 0 0 0" for n, name in enumerate(("nvme0n1", "nvme0n1p2", "dm-0"))))
        self.put("proc/stat", "cpu 1000 0 0 0 0 0 0 0 0 0")
        process(10, "firefox", 900_000_000, 0)
        disk(1_000_000)
        programs = perf.Programs()
        self.assertEqual(programs.read()["disk"], [])            # lo de antes de abrir no cuenta
        process(10, "firefox", 902_000_000, 1_000_000)
        process(11, "tar", 0, 6_000_000, 1_000_000)
        disk(1_000_000 + 20_000)
        seen = [{"name": "tar", "value": 5_000_000}, {"name": "firefox", "value": 3_000_000}, {"name": "", "value": 2_240_000}]
        self.assertEqual(programs.read()["disk"], seen)
        shutil.rmtree(self.root / "proc/11")
        self.assertEqual(programs.read()["disk"], seen)          # aunque ya haya terminado

    def test_each_disk_counts_once(self):
        self.put("proc/self/mounts", "/dev/sda2 /home btrfs rw 0 0\n/dev/sda2 / btrfs rw 0 0\ntmpfs /tmp tmpfs rw 0 0\n/dev/loop0 /snap squashfs ro 0 0")
        self.assertEqual([p["path"] for p in perf.places()], ["/"])


class Browsers(Home):
    def test_the_portal_tells_what_browsers_see(self):
        for said, mode in {"(<<uint32 1>>,)": "dark", "(<<uint32 2>>,)": "light", "": ""}.items():
            with mock.patch.object(gtk.shutil, "which", return_value="/usr/bin/gdbus"), mock.patch.object(gtk.subprocess, "run", return_value=subprocess.CompletedProcess([], 0, said, "")):
                self.assertEqual(gtk.heard(), mode)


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

    def test_locking_tells_the_interface_which_process_to_wait_for(self):
        """Los avisos esperan hasta que termina el proceso que da `plisse lock`: tiene que ser el de hyprlock."""
        tools = self.home / "tools"
        tools.mkdir()
        for name, body in {"pgrep": "exit 1", "hyprlock": 'echo "$$ $(ps -o stat= --ppid $$ | grep -c Z)" >"$HOME/lock"; sleep 0.3',
                           "quickshell": 'echo "$*" >"$HOME/told"'}.items():
            (tools / name).write_text(f"#!/bin/sh\n{body}\n")
            (tools / name).chmod(0o755)
        lock = [sys.executable, "-c", f"import sys; sys.path.insert(0, {str(ROOT / 'lib')!r}); from plisse import cli; cli.lock(None)"]
        env = {**os.environ, "PATH": f"{tools}:{os.environ['PATH']}"}
        self.assertEqual(subprocess.run(lock, env=env, check=False).returncode, 0)
        pid, leftovers = (self.home / "lock").read_text().split()
        self.assertTrue((self.home / "told").read_text().endswith(f"call lock watch {pid}\n"))
        self.assertEqual(leftovers, "0", "no deja procesos terminados a cargo de hyprlock")
        # Sin interfaz se bloquea igual.
        (tools / "quickshell").unlink()
        (self.home / "lock").unlink()
        self.assertEqual(subprocess.run(lock, env=env, check=False).returncode, 0)
        self.assertTrue((self.home / "lock").exists())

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
