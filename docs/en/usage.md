[Español](../uso.md) · **English**

# Usage

The interface is in Spanish only. Labels you will see on screen appear here in Spanish, with their meaning in parentheses.

## Wallpaper gallery

When you apply a wallpaper, the book closes and the stage lifts like a blind, showing the wallpaper you had. The chosen leaf folds like an accordion and opens from the center to the edges until it becomes the new one. On the other monitors it drops like a curtain. Meanwhile the palette is computed and the whole desktop is tinted.

That gesture is the *Cortina plisada* (pleated curtain) transition in **Ajustes › Fondos** (Settings › Wallpapers). With *Velo* (veil) or *Ninguna* (none), the gallery closes and the wallpaper fades in or changes instantly.

- Formats: JPEG, PNG, WebP, BMP, TIFF and GIF (first frame). AVIF, HEIC and JXL if Pillow supports them on your system.
- `R` or the refresh button reads the folders again. This also happens when the gallery opens.
- The last wallpaper is remembered. In **Ajustes › Fondos** (Settings › Wallpapers) you can ask for a random one at each start.

## Displays

**Ajustes › Pantalla** (Settings › Display) shows your monitors to scale; drag them to arrange them. It only offers the modes each monitor declares and the scales Hyprland accepts.

![Displays](../img/pantallas.jpg)

*Probar cambios* (test changes) applies them for **15 seconds**. If you do not confirm, everything goes back to how it was. A separate process does the restoring: it works even if you lose the picture or the interface closes. `Super` `⇧` `⌫` undoes it at once. Nothing is saved until you confirm.

**Variable refresh rate** (FreeSync, Adaptive-Sync, VRR). *Siempre* (always) keeps it on; *A pantalla completa* (when fullscreen) turns it on only when a window fills the whole screen. Below it you can read whether it is on right now and, if it cannot be, why. Your choice is kept even if the screen does not offer it yet. If it does not offer it:

1. Enable it in the monitor's own menu, with its buttons. It is usually called *FreeSync* or *Adaptive-Sync*.
2. Use DisplayPort if the monitor has it. Over HDMI it depends on the graphics card: AMD provides it if the monitor advertises it; NVIDIA, only with HDMI 2.1 screens; Intel, never.

**Color depth.** *8 bits* or *10 bits* per color. With 10, gradients come out smoother, if the screen has them: below you can read whether it declares less or has not accepted them.

**RGB range.** Which values the graphics card uses for black and white. If it does not match what the screen expects, black looks gray or shadows get crushed.

| Option | When |
|---|---|
| *Automático* (automatic) | The graphics card decides. Usually right |
| *Completo* (full) | 0 to 255: normal on a monitor. Try it if black looks gray |
| *Limitado* (limited) | 16 to 235: normal on a TV. Try it if shadows get lost in black |

The AMD and Intel drivers offer it; the NVIDIA one does not. The kernel forgets it when the machine powers off, so Plissé sets it again at login.

The **brightness** of an external monitor is here too and applies at once: see [Brightness](#brightness).

`plisse doctor` summarizes all of this per screen.

## Connectivity

**Ajustes › Conectividad** (Settings › Connectivity) brings together networks and Bluetooth. It also opens by clicking the network or Bluetooth icon in the bar, or the name under its arch in the control panel. Middle-clicking those icons turns the radio on or off.

![Connectivity](../img/conectividad.jpg)

**Networks**

- Click a network to connect. If it asks for a password, the row unfolds so you can type it; if it is wrong, it says so and you can fix it right there.
- The network in use shows address, gateway, DNS, band and speed. From it you can disconnect, forget it or decide whether it connects automatically.
- **Otra red** (other network) is for those that hide their name. Saved networks that are out of range can be forgotten from their own row.
- The wired connection appears at the top, and any VPNs you have in NetworkManager below it. In the control panel, the wired connection has its own arch: click it to disconnect or reconnect.

**Bluetooth**

- When you open the tab it scans for 40 seconds, unless something is connected: scanning makes headphone audio stutter. **Buscar** (search) scans at any time.
- Click a device to pair it. If it uses a code, it is shown or requested in the row itself.
- **Visible para otros** (visible to others) allows pairing from a phone for 3 minutes. Requests are only accepted while the tab is open, and you are always asked.
- If you turn it off, **it stays off after a restart**. Airplane mode respects it too.
- Turning it on also removes the system block and, if the service is stopped, starts it. The latter asks for the administrator password once.

**Modo avión** (airplane mode) turns off all radios. Afterwards you can turn on just Bluetooth or Wi-Fi.

### If another program manages the network

Choosing networks from here requires NetworkManager. If you use iwd, systemd-networkd, dhcpcd or netctl, your connection keeps working, but the list does not appear. Switching drops the network for a moment and you have to type the Wi-Fi password again, so Plissé does not do it for you.

Install it while you still have a connection:

```bash
sudo pacman -S --needed networkmanager
```

See which one is active:

```bash
systemctl list-unit-files --state=enabled | grep -E 'iwd|networkd|dhcpcd|netctl'
```

Disable the ones listed (here, iwd and systemd-networkd) and enable NetworkManager:

```bash
sudo systemctl disable --now iwd.service systemd-networkd.service
```

```bash
sudo systemctl enable --now NetworkManager.service
```

Log out and back in. To go back, disable NetworkManager and enable the ones you had.

## Clipboard and privacy

![Clipboard](../img/portapapeles.jpg)

`Super` `V` opens the history. Type to search, `←` `→` filter by type, `Enter` pastes, `Delete` forgets an item.

- By default the history lives in memory and **disappears when you log out**. You can keep it on disk from Settings.
- When images add up to too much (256 MB, or a quarter of the session folder if that is less; 1 GB on disk), the oldest ones are forgotten. Text does not count.
- What a password manager marks as secret is not saved, nor what is copied from excluded applications, nor what looks like a private key, a known token or a card number.
- `Ctrl` `P` turns on private mode: it stops saving until you turn it off.
- The trash button empties the history and deletes the thumbnails.
- The history window shows up black in screenshots and screen sharing.

## Screenshots

| Keys | |
|---|---|
| `PrtSc` | The whole screen (with several monitors, all of them) |
| `Super` `PrtSc` | The active window |
| `Super` `⇧` `S`, `Super` `C` or `⇧` `PrtSc` | An area: drag to draw it, or click to take the window or monitor underneath. `Esc` cancels |

![Screenshot](../img/captura.jpg)

They are saved in `~/Pictures/Capturas` (inside your system's pictures folder) and copied to the clipboard. When done, a paper copy appears in the corner: click to open it, the folder icon shows it in your file manager and right-click dismisses it. If something fails, it says what happened right there.

Also from the terminal: `plisse capture screen`, `window` or `area`.

## Sound and microphone

The control panel (`Super` `A`) has a pleated control for sound and another for the microphone. The button on its left mutes.

- On the keyboard, the volume keys move the sound, and with `⇧` the microphone.
- In the bar, the wheel or two fingers over the icons change the sound; over the microphone icon, the microphone.
- At zero they look the same as muted. The button restores the last audible level.
- Moving the level of a muted microphone does not unmute it: only its button and mute keys do that.
- The control and the icon appear only if a microphone is connected.

![Sound](../img/sonido.jpg)

**Ajustes › Sonido** (Settings › Sound) holds the rest:

- **Salida** (output): where it plays, the level and the left-right balance. Click **I** (left) or **D** (right) to hear only that speaker. The balance is kept when you raise or lower the volume.
- **Micrófono** (microphone): what others hear you with, a live meter and **Grabar y oírme** (record and listen), which records four seconds, plays them back and deletes the recording.
- **Aplicaciones** (applications): the volume of each one, and which output it goes to. *Automática* (automatic) follows the output in use.
- **Avisos** (notifications): how notifications sound, how loud and for which applications. See [Notifications](#notifications).
- Unfold a device to change its port (speakers, headphones, line) or the card mode (HDMI, analog, hands-free…), if it has them.

## Notifications

`Super` `N`, or the letter hanging next to the clock. Each application is an envelope. The chosen one comes to the front, opens and lets out its letter, with one notification on each fold; the one you are reading stays extended.

![Notifications](../img/notificaciones.jpg)

| Keys | |
|---|---|
| `←` `→` | Change envelope |
| `↑` `↓` | Change notification |
| `Enter` | Open what the notification offers; if it offers nothing, its application |
| `1` to `9` | Press one of its buttons |
| `Delete` | Dismiss the notification. You can also click the key drawn at the bottom |
| `⇧` `Delete` | Dismiss all of that application's |
| `D` | Do not disturb |

When you open a notification or press one of its buttons, the menu closes so you can see the application.

With the mouse: one click on an envelope opens it and another on a fold extends it; right-click dismisses. The wheel moves through notifications, and two fingers sideways through envelopes. The trash at the top empties everything.

**Unread.** While something is left to read, a letter with the number hangs next to the clock. Hovering over it says who it is from. Unread envelopes are colored and carry a wax seal. A notification counts as read when you open its envelope, click it when it appears on screen or close the menu.

**No molestar** (do not disturb) silences on-screen notifications, except urgent ones, and keeps them here. Toggle it with `D`, with the bell at the top, by middle-clicking the letter in the bar or in the control panel.

**On hold.** With something in fullscreen (a video, a game, `Super` `F`) or with the session locked, no notification appears or makes a sound, not even urgent ones. When you leave or unlock, you are told once, with a single sound. If it was a single one, it appears as is; if there were several, a sheet unfolds with how many there are and who they are from. Urgent ones appear separately, in full. Click the summary to open this menu, or right-click to put it away: they stay unread.

- With several monitors, the one you are using counts, which is where they would appear.
- `Super` `M` enlarges without covering the bar, so notifications appear there as usual.
- Switching to another workspace also counts as leaving. If you go back to fullscreen while the summary is still showing, it waits again.

![Notification settings](../img/avisos.jpg)

**How they sound.** Plissé has its own sounds, made of glass and paper: one for a notification, one that opens like a fan when you come back from fullscreen or from the lock screen, one for urgent ones and a light touch for details. Several notifications in a row sound once. In **Ajustes › Sonido › Avisos** (Settings › Sound › Notifications) you can hear them, set their volume or turn them off.

That is also where you decide which applications Plissé sounds for. Each one appears the first time it notifies you and stays on the list, even when the notification is gone:

- **Automático** (automatic): Plissé sounds, unless the application asks for silence or already makes its own noise. It learns that by itself: the first time you may hear both.
- **Siempre** (always): Plissé sounds no matter what. This is the one for Discord and others with a sound of their own: turn it off in their settings and choose this.
- **Nunca** (never): it does not sound for that application.

Telegram lets Plissé do the sound without touching anything; if you gave a chat its own tone, you hear that tone. And with **También en los programas** (in programs too), those that ask the desktop for their sounds, such as Dolphin, use the same ones.

The last 40 are kept and forgotten when you log out.

## Performance

`Super` `P`, or the arch button in the control panel. Each resource is a paper niche with ten arches, one inside another. They rise and take color from the inside out: **each arch is 10%**. At rest only the back door remains. All niches face the chosen one, and the card below tells its details.

![Performance](../img/rendimiento.jpg)

- `←` `→` change niche; `1` to `5` jump directly; `Esc` closes. You can also click them.
- The card shows the usage of each thread, the temperature and the applications working hardest or using the most memory, adding up all their processes; video memory; the space on each disk and who is using it, and what is downloaded and uploaded.
- Disks are used in bursts, so its list adds up what each application has read and written **since you opened the menu**. If you see activity and do not know whose it is, choose Disco (disk) and leave it open for a minute. «El sistema» (the system) is everything that is not one of your applications: services, logs and the file system itself.
- For disk and network an arch is not 10%: they use a scale that compresses large values, otherwise a video would be invisible next to a file copy. The figure is exact.
- It only measures while it is visible. Closed, it costs nothing, and so it keeps no history.

## Energy

`Super` `K`, or the pinwheel button in the control panel. A paper pinwheel shows the current profile: in **Ahorro** (saver) it is a bud, in **Equilibrado** (balanced) it opens halfway and in **Rendimiento** (performance) it unfolds completely and spins. The change applies as soon as you choose it.

![Energy](../img/energia.jpg)

- `↑` `↓` change profile; `1` to `3` jump directly; `Space` moves to the next one; `Esc` or `Enter` close. You can also click a profile, click the pinwheel or use the wheel over it.
- On a laptop it tells how much battery time is left and how much power is being drawn.
- If the machine slows down because of heat, or because it is on your lap, it says so. If an application asked for a profile, it says which one; choosing another releases it.
- The profile survives a shutdown.

Profiles come from `power-profiles-daemon`; the installer offers it as optional. To add it later:

```bash
sudo pacman -S --needed power-profiles-daemon
```

There is nothing to enable or restart: open the menu and it is there.

**If you use TLP, TuneD, auto-cpufreq or system76-power**, that program stays in charge: `power-profiles-daemon` would stop it when starting, so Plissé neither offers it nor wakes it while another one is running. With the `tlp-pd` package (TLP) or `tuned-ppd` (TuneD), the menu drives those profiles.

## Touchpad

**Ajustes › Atajos y touchpad › Touchpad** (Settings › Shortcuts and touchpad) decides how you scroll:

- **Dos dedos** (two fingers), as usual, or **el borde** (the edge): a single finger up and down the right side, and sideways along the bottom.
- **Desplazamiento natural** (natural scrolling): the content follows your fingers, as on a phone. Turned off, it goes the other way, like a mouse wheel. It applies to both methods.

The change takes effect immediately and is kept. It is one method or the other: with the edge, two fingers stop scrolling. If `user.lua` sets either of them, it wins, and the page says so.

In lists and in Settings the sheet sticks to your fingers and keeps going with inertia when you let go. You can also drag the scrollbar, or click on its track to jump. With animations set to *Serenas* (calm) inertia is shorter, and with *Ninguna* (none) it disappears.

## Player

![Player](../img/reproductor.jpg)

`Super` `R`, or a click on the music in the bar. It controls what is **already playing** in any application that announces itself to the system (MPRIS): Spotify, Firefox, Chromium, VLC, Elisa… mpv needs the `mpv-mpris` package.

| Keys | |
|---|---|
| `Space` | Pause or resume |
| `←` `→` | Back or forward 5 seconds |
| `⇧` `←` `→` | Previous or next song |
| `↑` `↓` · `M` | Volume · mute |
| `S` · `R` | Shuffle · repeat |
| `PgUp` `PgDn` | Another source |
| `1` … `9` · `0` | A specific source · automatic |

**Choosing the source.** When several applications have music, they appear folded under the cover with their icons. Click one and the player, the bar and the media keys work only with it, even if another starts playing later. *Lo que suene* (whatever is playing) goes back to following the latest one. Below you can read which output it is playing through; click it to change it.

The pleated edge measures the song: click or drag on it to seek. The media keys always work, even with the player closed. In the bar, middle-click pauses and the wheel changes the volume; it can be hidden in **Ajustes › Apariencia** (Settings › Appearance).

## Login screen (SDDM)

It carries your wallpaper, your palette and your light or dark mode, and updates itself every time you change them. If several people use the machine, each one sees their own.

- `Enter` logs in, `Alt` `←` `→` switches person and `F2` switches session.
- Power off and restart require a second press.
- Your portrait comes from `~/.face`, if it exists. After changing it: `plisse theme apply`.
- It is installed with everything else. To add it later or use it instead of another one, run the installer again with `--sddm`.

To preview it without logging out:

```bash
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/plisse
```

## Color

- **Del fondo** (from the wallpaper): the palette comes from the colors of the image. **Paleta fija** (fixed palette): one of the six house palettes.
- **Oscuro** (dark), **Claro** (light) or **Según el fondo** (follow the wallpaper: light if the image is bright). Firefox and other browsers follow at once if their theme is set to *Automatic*, which is the norm.
- **Acento** (accent): automatic, one of the wallpaper's colors or your own in hexadecimal. If it lacks contrast, its lightness is adjusted.

## Icons

**Ajustes › Apariencia › Iconos** (Settings › Appearance › Icons) shows the installed themes, each with its own icons. Choosing one changes it at once in Dolphin and other Qt applications, in the launcher, in notifications and in GTK applications.

![Icon selector](../img/iconos.jpg)

- If the theme has light and dark variants (Papirus, Tela, Colloid…), it appears only once and the variant follows the mode.
- **Conservar las carpetas de Plissé** (keep Plissé folders) keeps the pleated folders, tinted with your accent, and takes everything else from the chosen theme. In GTK the folders are always the theme's.
- To add more, install them with pacman or from the AUR, or copy their folder into `~/.local/share/icons`, and press *Buscar* (search). For example:

```bash
sudo pacman -S papirus-icon-theme
```

- If you uninstall the one you were using, it goes back to Plissé's on the next theme change, and `plisse doctor` warns about it.

## Default applications

**Ajustes › Aplicaciones** (Settings › Applications) decides which program opens what: browser, mail, files, terminal, text, images, video, music, PDF and archives. Click a row to unfold it and choose. With the keyboard: `Tab`, `Enter` and `Esc` to fold.

![Default applications](../img/aplicaciones.jpg)

- The choice is saved in `~/.config/mimeapps.list`, the file that Dolphin, browsers, `xdg-open` and GTK applications read. If you change it from another program, it shows here.
- **Archivos** (files) also decides `Super` `E`; **Terminal**, `Super` `Enter`, the console programs in the launcher and «Open terminal» in Dolphin.
- Only installed programs that declare they can open that type are offered. If the chosen one does not open every format, the row says which ones another program opens.
- If `user.lua` sets `plisse.terminal` or `plisse.files`, it overrides the shortcuts, and the row says so.
- A program that was already open may need to be restarted. Dolphin, for example, to use the new terminal.

Also from the terminal:

```bash
plisse apps set browser firefox
```

## File chooser

When an application asks to open, save or choose a folder, the window is Plissé's: in the wallpaper's colors and always within the screen. On a small one it first hides the preview and reduces the places to icons.

![File chooser](../img/archivos.jpg)

| Keys | |
|---|---|
| Typing | Searches here and in subfolders. If it starts with `/` or `~` it is a path, and `Tab` completes it |
| `↑` `↓` · `Enter` | Move · open the folder or choose the file |
| `Backspace` · `Alt` `←` `→` | Up one folder · back and forward |
| `Space` · `⇧` + arrows · `Ctrl` `A` | Mark several, if the application allows it |
| `Ctrl` `1` · `2` | List · tiles |
| `Ctrl` `N` · `Ctrl` `H` | New folder · show hidden files |
| `Ctrl` `L` | Type the path |
| `Ctrl` `Enter` | Choose the folder you are in |

- Clicking outside does not cancel: the window folds into a tab at the bottom so you can look at what is behind it. Click the tab to go on. `Esc` cancels.
- On the left are your folders, whatever you have pinned in Dolphin and the connected drives.
- If you are about to replace a file, it asks first.
- It remembers the view, the sort order and the last folder.
- Thumbnails are the same ones Dolphin uses.

To go back to the GTK window, turn off **Ajustes › Aplicaciones › Elegir archivos con Plissé** (choose files with Plissé).

**Firefox** uses its own until told otherwise: open `about:config`, look for `widget.use-xdg-desktop-portal.file-picker` and set it to `1`.

## Brightness

The keys change the brightness of **the screen you are using**, whether the laptop's or an external monitor. The control panel has one slider per screen, and **Ajustes › Pantalla** has the one for the selected screen.

The minimum is **1%**, shown as «1»: dim, but never off. After 4 minutes of inactivity the laptop screen dims, and it gets its brightness back as soon as you return.

**External monitors.** Plissé talks to them over the video cable itself (DDC/CI). If a slider does not appear, Settings says why. The usual fixes:

1. Enable **DDC/CI** in the monitor's own menu, with its buttons. Some also block it with a picture mode, such as sRGB, HDR or power saving.
2. Connect it directly. Some adapters and docks do not pass those commands through.

If the control panel was already open when you enabled it, close it and open it again. From a monitor that does not respond, the keys control the laptop screen.

## Motion

*Completas* (full), *Serenas* (calm: short fades, no perspective or parallax) or *Ninguna* (none).

Workspaces arrive from where they are: going to a higher number, the new one comes in from the right; to a lower one, from the left.

## The `plisse` command

| Command | |
|---|---|
| `plisse wallpaper set PATH` · `next` · `prev` · `random` | Change the wallpaper |
| `plisse theme dark` · `light` · `auto` · `toggle` | Mode |
| `plisse theme preset NAME` · `wallpaper` | Color source |
| `plisse icons list` · `set NAME` | Icon themes |
| `plisse apps list` · `set ROLE NAME` | Default applications |
| `plisse apps run -- PROGRAM` | Run a program in the chosen terminal |
| `plisse link bluetooth on` · `off` | Bluetooth; turning it on removes the block |
| `plisse link airplane on` · `off` | Airplane mode |
| `plisse link hidden NAME` | Connect to a hidden network; asks for the password |
| `plisse open settings bluetooth` · `touchpad` | Open that tab directly |
| `plisse touchpad scroll fingers` · `scroll edge` | Scroll with two fingers or along the edge |
| `plisse touchpad natural on` · `off` | Natural scrolling |
| `plisse link status` | Network and radio status |
| `plisse sound status` · `mode` · `port` · `move` | Cards, ports and each application's output |
| `plisse sound test left` · `right` · `both` | Test the speakers |
| `plisse perf` | System usage, as text |
| `plisse energy` · `saver` · `balanced` · `performance` · `next` | Show or change the power profile |
| `plisse brightness up` · `down` | Brightness; with no built-in screen, that of the monitor in use |
| `plisse ddc list` | Which external monitors respond and at what brightness |
| `plisse library [--force]` | Update the library |
| `plisse open gallery` · `clipboard` · `player` · `launcher` · `control` · `notifications` · `performance` · `energy` · `session` · `settings [section]` | Open a screen |
| `plisse media toggle` · `next` · `previous` · `stop` · `status` | Whatever is playing |
| `plisse media sources` · `source NAME` · `source auto` | Player sources |
| `plisse clip wipe` · `pause on` · `pause off` | Clipboard |
| `plisse display confirm` · `revert` | Display test in progress |
| `plisse config [key] [value]` | Read or change a setting |
| `plisse shell restart` | Restart the interface |
| `plisse doctor` | Check the installation |
