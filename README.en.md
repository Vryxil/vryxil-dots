[Español](README.md) · **English**

# Plissé

**A desktop of paper and pleated fabric for Arch Linux and Hyprland.**

*What is active unfolds; everything else stays folded.*

> **Language:** this documentation is available in English, but the interface, the installer and the messages of the `plisse` command are in Spanish only. Where the docs name something you will see on screen, the Spanish label is given with its meaning.

![Wallpaper gallery](docs/img/galeria.jpg)

Plissé is a complete environment: bar, wallpaper gallery, settings, clipboard, player, notifications, performance, energy, launcher, file chooser, calendar, session and lock screen, with Kitty, Dolphin and the login screen (SDDM) dressed in the same material. Matte surfaces, grazing light, book typography and a single gesture for everything: unfolding.

| | |
|---|---|
| ![Kitty and Dolphin, dark](docs/img/escritorio-oscuro.jpg) | ![Kitty and Dolphin, light](docs/img/escritorio-claro.jpg) |
| **Dark.** Kitty and Dolphin take their colors from the wallpaper | **Light.** Its own palette, not an inversion |
| ![Notifications](docs/img/notificaciones.jpg) | ![Performance](docs/img/rendimiento.jpg) |
| **Notifications.** One envelope per application, with its letter inside | **Performance.** Each arch that rises is 10% of load |
| ![Energy, performance profile](docs/img/energia.jpg) | ![Energy, saver profile](docs/img/energia-claro.jpg) |
| **Energy.** In Rendimiento (performance) the pinwheel unfolds completely and spins | **Energy.** In Ahorro (saver) it folds up and loses its color |
| ![Opening files](docs/img/archivos.jpg) | ![Saving a file](docs/img/archivos-claro.jpg) |
| **File chooser.** The one applications open, with a preview | **Saving.** In the wallpaper's colors and sized to your screen |
| ![Player](docs/img/reproductor.jpg) | ![Clipboard](docs/img/portapapeles.jpg) |
| **Player.** The pleated edge measures the song | **Clipboard.** Text, images, links and colors |
| ![Launcher](docs/img/lanzador.jpg) | ![Control panel](docs/img/tocador.jpg) |
| **Applications.** Type and open | **Tocador (control panel).** Calendar, switches, sound and microphone |
| ![Session](docs/img/sesion.jpg) | ![Screenshot](docs/img/captura.jpg) |
| **Session.** Five doors; the chosen one opens | **Screenshots.** A paper copy, ready to open |
| ![Login screen](docs/img/entrada.jpg) | ![Lock screen](docs/img/bloqueo.jpg) |
| **Login (SDDM).** With your wallpaper and palette | **Lock.** The same door, closed |

### Settings

Nine sections in an accordion: display, connectivity, sound, wallpapers, appearance, applications, clipboard, shortcuts and touchpad, and about.

| | |
|---|---|
| ![Appearance](docs/img/ajustes.jpg) | ![Display](docs/img/pantallas.jpg) |
| ![Connectivity](docs/img/conectividad.jpg) | ![Sound](docs/img/sonido.jpg) |
| ![Default applications](docs/img/aplicaciones.jpg) | ![About](docs/img/acerca.jpg) |

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/Vryxil/vryxil-dots/main/install.sh | bash
```

The installer first shows **everything** it is going to do and waits for your answer (`s` or `y` to accept, `n` to decline). To see the plan without installing anything:

```bash
curl -fsSL https://raw.githubusercontent.com/Vryxil/vryxil-dots/main/install.sh | bash -s -- --dry-run
```

If you would rather read the code first:

```bash
git clone https://github.com/Vryxil/vryxil-dots.git ~/plisse && ~/plisse/install.sh
```

It needs Arch Linux (or a derivative) and Hyprland 0.55 or later; if Hyprland is missing, it installs it. All packages come from the official repositories. If you have `paru` or `yay`, it uses them.

### What happens to what you already have

| File | What Plissé does |
|---|---|
| `~/.config/hypr/hyprland.conf` | Not touched. Hyprland gives priority to the new `hyprland.lua`. |
| `~/.config/hypr/hyprland.lua` | You are warned, it is backed up and replaced. |
| `~/.config/hypr/user.lua` | Created once, with your keyboard layout. After that it is yours alone. |
| `~/.config/kitty/kitty.conf` | Kept. Two marked `include` lines are added. |
| `~/.config/kdeglobals` | Only the theme keys change. The previous ones are saved. |
| `~/.config/dolphinrc` | Only created if it does not exist. |
| `~/.config/mimeapps.list` | Folders open with Dolphin if you had not chosen anything else. The rest changes only when you choose it. |
| `/etc/sddm.conf` | If it already picks a theme, it is backed up and only that line changes. |
| Another login screen (GDM, LightDM, ly…) | Not touched, unless you ask for it with `--sddm`. |

Only two things live outside your home folder, which is why they ask for administrator permission:

- **The login screen.** If you have none, the installer adds SDDM and asks before enabling it. Skip it with `--no-sddm`.
- **The permission for external monitors**, which allows changing their brightness over the cable and their RGB range. It is [five small files](docs/en/architecture.md#files-on-your-system). Skip it with `--no-monitor`.

Backups are kept in `~/.local/state/plisse/backups/` (the SDDM one in `/var/lib/plisse/copias/`) and are never deleted. Running the installation again duplicates nothing, and if something fails while copying, everything is rolled back.

### Update

Run the installer again. It copies what is new and **removes what Plissé no longer uses**, including anything left behind by old versions. If you had edited one of those files, it is not deleted: it is set aside in the backups. Your settings, your wallpapers and `user.lua` are left alone.

### Uninstall

```bash
plisse uninstall
```

It removes everything: its files, settings, history and cache, and **the packages it installed, with their dependencies**. It gives you back what you had and sets aside (without deleting) anything you edited. Before starting it shows the full list and waits for your answer.

- Packages you already had stay, as do those another program needs now and, if someone else on the computer uses Plissé, all of them.
- Your wallpapers, your screenshots and the backups of your files stay too.
- With `--no-packages` no package is touched.

## Shortcuts

| Keys | |
|---|---|
| `Super` `W` | Wallpaper gallery |
| `Super` `V` | Clipboard |
| `Super` `R` | Player |
| `Super` `N` | Notifications |
| `Super` `P` | System performance |
| `Super` `K` | Power profile: saver, balanced or performance |
| `Super` `Space` | Applications |
| `Super` `A` | Control panel: calendar, switches, sound and microphone |
| `Super` `,` | Settings |
| `PrtSc` · `Super` `PrtSc` | Capture the screen · the active window |
| `Super` `⇧` `S`, `Super` `C` or `⇧` `PrtSc` | Capture an area |
| `Super` `S` · `Super` `Alt` `S` | Open the drawer · put the window in it |
| `⇧` + volume keys | Raise, lower or mute the microphone |
| `Super` `⇧` `P` | Pin the window on top across all workspaces |
| `Super` `Esc` | Log out, suspend or power off |
| `Super` `L` | Lock |
| `Super` `⇧` `T` | Light or dark |
| `Super` `⇧` `W` | Random wallpaper |
| `Super` `Enter` · `E` · `Q` | Terminal · Files · Close window |
| `Super` `F` | Maximize |
| `Super` `⇧` `⌫` | Undo a display test |

The full list is in **Ajustes › Atajos y touchpad** (Settings › Shortcuts and touchpad), read live from Hyprland, so it includes yours, under the name you give them in `description`.

In the gallery: `←` `→` choose, `↑` `↓` change collection, `Enter` applies, `Space` previews without closing, `F` marks a favorite, `Esc` closes. Mouse, wheel and dragging work too.

## Your wallpapers

They go in `~/Pictures/Wallpapers` (your system's pictures folder, whatever its name). Each subfolder is a collection. You can change the path or add more in **Ajustes › Fondos** (Settings › Wallpapers). Damaged files are skipped, with the reason shown.

## Customize

- Everything visual, in **Ajustes** (Settings).
- Wi-Fi, wired, VPN and Bluetooth, in **Ajustes › Conectividad** (Connectivity).
- Output, microphone, balance and per-application volume, in **Ajustes › Sonido** (Sound).
- How notifications sound, how loud and for which applications, in **Ajustes › Sonido › Avisos** (Sound › Notifications).
- Which program opens what, and which window is used to choose files, in **Ajustes › Aplicaciones** (Applications).
- Scrolling with two fingers or along the touchpad edge, and in which direction, in **Ajustes › Atajos y touchpad** (Shortcuts and touchpad).
- Hyprland, in `~/.config/hypr/user.lua`: it loads last and always wins.
- Kitty, in `~/.config/kitty/kitty.conf`, between the two Plissé blocks.
- Everything in the interface can also be done from the terminal: `plisse --help`.

If something is not right:

```bash
plisse doctor
```

## Documentation

- [Usage](docs/en/usage.md): settings, displays, connectivity, sound, notifications, performance, energy, files, touchpad, clipboard, privacy and the `plisse` command.
- [Design](docs/en/design.md): the idea, the shape, the motion and the color.
- [Architecture](docs/en/architecture.md): components, flow, technologies chosen and discarded, development.
- [Limitations](docs/en/limitations.md): what cannot be done, and what is done instead.

## Credits

Developed by [Vryxil](https://github.com/Vryxil). Built on [Hyprland](https://hypr.land), [Quickshell](https://quickshell.org), [cliphist](https://github.com/sentriz/cliphist), [Kitty](https://sw.kovidgoyal.net/kitty/) and [Dolphin](https://apps.kde.org/dolphin/). Typefaces Newsreader (Production Type), Hanken Grotesk (Alfredo Marco Pradil) and DM Mono (Colophon Foundry). The included wallpapers and icons are original.

## License

Copyright © 2026 Vryxil.

Plissé is free software under the [GNU General Public License, version 3](LICENSE) (GPL-3.0). You can use, study, modify and share it; if you distribute a modified version, it must carry this same license and include its source code. It comes with no warranty.

The license covers the code, the icons, the wallpapers and the sounds. The typefaces in `share/fonts` keep their own, the SIL Open Font License 1.1, included next to them.
