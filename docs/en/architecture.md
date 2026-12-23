[Español](../arquitectura.md) · **English**

# Architecture

```
install.sh · uninstall.sh   entry points; they set up Python and delegate to installer/
installer/plisse_setup/     plan, backups, record, rollback, presentation
bin/plisse                  command launcher
lib/plisse/                 Python engine (standard library + Pillow)
  color/                      OKLCH, extraction, palette and fixed palettes
  targets/                    Hyprland, Kitty, KDE/Dolphin, hyprlock, GTK, SDDM
  library · display · clipboard · theme · icons · apps · settings · doctor · cli
  link · pairing              radios, hidden networks, VPN and Bluetooth codes; Quickshell provides the lists
  sound · perf                cards, ports and sound tests; sensors, graphics and the heaviest applications
  energy                      who manages the power profiles, and changing them
  brightness.sh               dimming on idle and brightness keys when the interface is not running
  ddc                         external monitor brightness over the video cable (DDC/CI)
  process                     ties helpers to the interface: if it closes, even abruptly, so do they
  drm                         what each monitor declares and RGB range; also the administrator command that changes it
  greeter_root · monitor_root what gets installed as administrator (SDDM · monitor permissions)
shell/                      QML interface for Quickshell
  core/                       state: theme, settings, motion, audio, music, notifications…
  design/                     design system: Sheet, Pleat, Button, Toggle…
  surfaces/                   screens: Gallery, Settings, Clipboard, Player, Bar…
  shaders/                    fold, leaf, stage, niche, pinwheel, envelope, letter (GLSL and compiled .qsb)
config/                     hypr/, kitty/, dolphin/, sddm/
share/                      original wallpapers, typefaces and icons
tools/                      icon and wallpaper generators
tests/                      tests and tests/check.sh
```

## How a wallpaper change flows

1. The gallery runs `plisse wallpaper set PATH`.
2. The engine validates the image and writes `wallpaper.json`. If it is no good, nothing changes.
3. It computes the palette, writes `palette.json` and notifies each target:
   - **Hyprland**: `generated/theme.lua`, applied live with `hyprctl eval`, without reloading.
   - **Kitty**: `colors.conf` and `SIGUSR1`. Open windows repaint.
   - **Dolphin and Qt**: color scheme, icons, `kdeglobals` and a D-Bus notice. Repaints live.
   - **hyprlock** and **GTK**: color file and light or dark mode.
   - **SDDM**: a lightweight copy of the wallpaper and the palette in `/var/lib/plisse/greeter/USER/`.
4. The interface watches those two files and animates the transition.

Each target fails on its own and its result goes into `theme-report.json`, which `plisse doctor` reads. The interface does not decide colors or touch configurations: it only calls the command. That is why everything it does can also be done from the terminal.

## Files on your system

| Path (they honor the XDG variables) | |
|---|---|
| `~/.local/share/plisse/` | Interface, engine and wallpapers |
| `~/.config/plisse/settings.json` | Settings |
| `~/.config/hypr/plisse/` | Hyprland configuration; `generated/` is rewritten |
| `~/.local/state/plisse/` | Current wallpaper, palette, favorites, log and backups |
| `~/.local/share/icons/Plisse/` · `Plisse-THEME/` | Pleated folders, alone or combined with another theme (links, not copies) |
| `~/.cache/plisse/` | Previews; safe to delete |
| `$XDG_RUNTIME_DIR/plisse/` | Clipboard history for the session |

Outside your home folder, for the login screen:

| Path | |
|---|---|
| `/usr/share/sddm/themes/plisse/` | The theme. It is code, so it belongs to the administrator |
| `/etc/sddm.conf.d/zz-plisse.conf` | Selects the theme |
| `/etc/X11/xorg.conf.d/90-plisse-teclado.conf` | Your keyboard layout, only if the system one differs and you agree to match them |
| `/var/lib/plisse/greeter/USER/` | Your wallpaper, palette and portrait. It is yours: `plisse` writes there without privileges |
| `/var/lib/plisse/sddm.json` · `copias/` | What was there before, so it can be restored |

And to control external monitors (not installed with `--no-monitor`):

| Path | |
|---|---|
| `/etc/modules-load.d/plisse-monitor.conf` | Loads `i2c-dev`, the door for talking to the monitor |
| `/etc/udev/rules.d/70-plisse-monitor.rules` | Lets whoever holds the session use it, and only on the graphics card's buses |
| `/usr/lib/plisse/screen-range` | The command that changes the RGB range |
| `/usr/share/polkit-1/actions/org.plisse.monitor.policy` | Allows that command without a password, only to whoever is sitting at the machine |
| `/var/lib/plisse/monitor.json` | Who uses it, so it can be removed when nobody is left |

The theme holds no second copy of the design: the installer assembles it from the pieces in `shell/design`, the shaders and the blocks marked as shared in `shell/core/Theme.qml` and `Motion.qml`. What each person writes is data (an image and a list of values), never code that SDDM will run.

## RGB range

Hyprland does not offer it and the kernel only accepts it from whoever controls the screen. `screen-range` briefly borrows Hyprland's descriptor (`pidfd_getfd`), changes the *Broadcast RGB* property and exits. It only looks at processes belonging to the caller, only accepts three values and takes no paths. The change goes through the same 15-second test as the other display settings.

## Processes

In a session there is **one** Quickshell instance, a clipboard watcher with two `wl-paste`, `hypridle` and the permission agent. All of them check whether they already exist before starting. The one that handles Bluetooth codes only lives while its tab is open. The same goes for `plisse sound watch` and `plisse perf watch`, which only measure while **Sonido** (sound) or **Rendimiento** (performance) is being viewed. `plisse ddc serve` handles external monitors: it starts with the first brightness command and exits after 20 seconds of disuse. While alive it does not wake up: it waits for commands, and out of a burst keeps the last one, so as not to flood the cable. Hyprland launches the permanent ones once per session, not on every reload.

Notifications on hold do not poll either. Fullscreen is reported by the windows themselves, and for the lock `plisse lock` gives its process number, which `hyprlock` inherits, and a `waitpid` sleeps until it ends. New audio streams are only watched while on hold. They are silenced with `softMute`, which is separate from the mixer's mute and which WirePlumber does not save.

At rest there is no timer left measuring anything: Performance reads `/proc` every two seconds, but only while it is open. All of Plissé, left alone, uses around 0.1% of one core.

A continuous animation forces the whole screen to be redrawn sixty times per second, however small it is. That is why the Performance arches do not animate at the screen's refresh rate: with each reading they advance in six steps and stop, and the interface figures and the engine figures are requested together so that they share a redraw.

Preparing a screen for the first time (shaders, fonts, textures) costs more than one frame. That is why `Overlay` draws it folded for three frames and only then starts moving it: the dimming responds to the key and the gesture plays out whole, without a jerk at the start. Whatever appears halfway through the gesture is also drawn in those frames, at an invisible opacity: otherwise its shader would compile then. The gallery loads its leaves from the chosen one outwards, and each Settings page is created before its leaf opens.

The `plisse` command is used by the shortcuts, so it starts with the bare minimum: it loads only the modules of the requested verb, and the clipboard and screenshots go straight to their module. The batch of fixed palettes is computed once per version and saved.

The gesture of opening an envelope comes from a single value, `lift`, from 0 to 1: position, rotation, flap and letter are segments of it. That way you can switch envelopes halfway through opening and everything goes back the way it came.

## Technologies

| Chosen | Why | Discarded |
|---|---|---|
| **Quickshell** (QML) | Shaders, perspective meshes, Wayland layers, global shortcuts, notifications, PipeWire and tray in a single process. It is in the official repositories. | Rofi, Waybar and the like: they allow neither perspective nor a single choreography. AGS: GTK, without fine control over drawing. |
| **Wallpaper drawn by the interface** | The gallery becomes the wallpaper without a seam. | hyprpaper, awww: another process and without that continuity. |
| **Own color engine** | Guarantees contrast in both modes and has its own character. | matugen and pywal: they give the Material look or palettes without guaranteed contrast. |
| **NetworkManager and BlueZ, through Quickshell** | Almost everyone uses them and they report every change without being polled. NetworkManager is not installed on its own: changing who manages the network is your decision. | nm-applet and blueman: other windows with another design. |
| **power-profiles-daemon** | It reports every change over D-Bus, asks for no password, and TLP and TuneD offer the same interface. It starts by itself when used. | Writing to `/sys`: it needs administrator rights and clashes with whoever already manages power. |
| **cliphist + wl-clipboard** | Reliable, small, with text and images. | A history of our own: more code with no advantage. |
| **plasma-integration + Breeze** | Dolphin reads the KDE scheme and repaints live, without losing features. | Kvantum and qt6ct: they break part of the KDE integration. |
| **Configuration in Lua** | It is Hyprland's current format. | `hyprland.conf`: the previous format. |

## Development

```bash
tests/check.sh
```

Runs everything; `tests/check.sh engine`, `setup`, `entrance`, `lint` or `hyprland` run one group.

- `PLISSE_SHELL=path` uses a different interface folder.
- `PLISSE_SYSROOT=path` changes the system root to test the SDDM part without touching yours.
- `PLISSE_SLOW=8` slows the animations down so they can be reviewed.
- `PLISSE_DEV=1` reloads the interface when a file is saved.
- `tools/build-shaders.sh` recompiles the shaders after editing them (needs `qt6-shadertools`).
- `python3 tools/build-icons.py` regenerates the icons from the strokes in `shell/design/Glyph.qml`.
