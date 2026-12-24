[Español](../limitaciones.md) · **English**

# Limitations

What cannot be done today, or not entirely, and what is done instead.

**Other applications' windows.** Hyprland applies a single radius to all four corners, so the petal corner only exists in the Plissé interface. Windows use a radius from the same family.

**Kitty does not fade colors.** When the theme changes it repaints instantly, but without a transition: Kitty does not offer one.

**Dolphin.** Color, font, icons and selection follow the theme live. The shape of buttons and panels is Breeze's; changing it would require a Qt style in C++ compiled for each version.

**`kdeglobals` is shared with Plasma.** If the same user also uses Plasma, you will see Plissé's colors there. `plisse uninstall` restores them.

**GTK.** GTK applications receive the light or dark mode and the icon theme, not the palette. libadwaita does not reliably support external themes. With Plissé's icons, GTK keeps whatever it had, because it cannot tint folders with the accent.

**Icons.** The chosen theme dresses the applications. The icons of the interface itself (bar, settings, buttons) are Plissé drawings and do not change. An application that ships its icon outside any theme keeps it.

**Networks.** Choosing networks requires NetworkManager; with iwd, systemd-networkd or others, the section says so and [the steps to switch](usage.md#if-another-program-manages-the-network) are manual. Company or university networks, which ask for a user name or certificate, are added with `nm-connection-editor` and then used from here. A VPN must have its password saved. You cannot share the connection or change the IP or DNS by hand.

**Bluetooth.** Without `python-gobject` only devices that use no code can be paired. Files are not sent or received. BlueZ barely explains why a connection fails, so the message is generic. If the service is started with the session already open, the interface restarts once to see it. Turned off from Plissé it stays blocked in the system, which is what keeps it off after a restart: `bluetoothctl power on` does not turn it on; do it from here or with `rfkill unblock bluetooth`.

**Touchpad.** The edge and two fingers do not work at the same time: the driver only accepts one method. Some models do not offer the edge. The strip and its width are decided by the driver.

**Default applications.** Each program can ignore them: some ask or bring their own list. Plissé's colors only dress Kitty and Dolphin; if you choose another terminal or file manager, they keep their own. A GTK application that opens a console program uses the terminal it knows, not the chosen one.

**File chooser.** It is seen by applications that ask the system: Chromium and the browsers derived from it, Electron ones and Flatpak ones. [Firefox](usage.md#file-chooser) needs a setting. Those that bring their own window keep it: KDE's show Plissé's colors, and GTK's their own, but never larger than the screen. It does not delete or rename files, and only makes thumbnails of images; video ones appear if Dolphin already made them. If the interface is not running, the GTK window appears.

**Clipboard.** Text you copy by hand from a web page carries no secret marker. If it is an ordinary password, Plissé cannot tell it apart: use private mode. Per-application exclusions look at the active window at the moment of copying. `cliphist` does not keep images over 5 MB: you can paste them, but they do not enter the history.

**Auto-paste.** It sends `Ctrl` `V`, or `Ctrl` `⇧` `V` in known terminals. If an application uses another combination, the item stays copied and you paste it by hand.

**Player.** It controls what is playing in other applications; it does not open files or keep a library. Cover, shuffle, repeat and position depend on what each application offers: what it does not offer is disabled. A live stream has no duration, so the fan cannot be moved.

**Player sources.** Each application counts as one source. A browser usually announces only the tab that is playing, so you cannot choose between two tabs.

**Spectacle does not work on Hyprland.** It asks KWin, Plasma's compositor, for screenshots, and without it shows an error. It does not interfere with Plissé's keys; you can keep it if you also use Plasma.

**Screenshot keys on some laptops.** Some send `Super` `⇧` `S` instead of `PrtSc`, as on Windows: on those the key captures an area and not the whole screen.

**Virtual microphones.** Quickshell does not show virtual sources, such as the EasyEffects one. If the default is one of them, the control panel, the bar and the keys control the physical microphone.

**Sound.** Modes and ports are the ones each card declares, with the name its driver gives them, often in English. Balance only appears on stereo devices. An application can claim its own output and ignore the chosen one.

**Notifications.** They are grouped by the name each application gives; those coming from a browser all go in its envelope, because it is the one notifying. «Abrir» (open) takes you to the application's window, and to the specific conversation only if the notification offers it. You cannot reply by typing from the notification. Those an application withdraws on its own disappear from here too.

**Notification sounds.** Plissé cannot turn off another application's own sound: that is done in its settings. In *Automático* (automatic) it recognizes one that makes its own noise because it opens and closes a short audio stream under its name as it notifies. If it uses a stream it already had open, that goes unnoticed and both are heard: choose *Nunca* (never) for it, or turn its own off. All the websites of a browser count as a single application. A notification that replaces another does not sound again.

**Notifications on hold.** With Plissé's sound, silence is complete. If the application makes its own, the audio stream it opens at the same time as it notifies is silenced in PipeWire for about five seconds, and then returns to its volume. Whatever was already playing is left alone. So if an application plays its sound before notifying, an instant of it may be heard; if it uses a stream it already had open, it is heard; and an incoming call starts to be heard after those seconds, so that you do not miss it. Locking is recognized when done by `plisse lock`, which is what `Super` `L`, the session menu and inactivity use: if you launch `hyprlock` yourself, notifications do not wait.

**Performance.** What you see depends on what the machine publishes. AMD graphics usage is read from the driver; NVIDIA's needs the library from the `nvidia-utils` package; Intel does not publish it, so it is computed from the time spent awake, and is approximate. A sleeping graphics card is not asked, because answering would wake it. It keeps no history: it only measures with the menu open. The kernel only lets you see how much disk your own processes use; the administrator's ones appear together as «el sistema» (the system). An application counts when it asks to write and the disk when it actually does, a few seconds later, so the two figures do not match instantly. It does not close processes.

**Energy.** The profiles are the ones the machine offers to `power-profiles-daemon`: many desktops and some laptops have no Performance profile, and the menu says so. It does not switch by itself when plugging in or unplugging, and a profile cannot be tweaked; that is what TLP is for, and it can be driven from here with `tlp-pd`. From a remote session (SSH) the system does not allow changing it.

**Light and dark mode in browsers.** On Hyprland they do not look at the GTK settings: they ask a service provided by `xdg-desktop-portal-gtk`, and the installer adds it. If you picked a theme by hand in Firefox, that one wins.

**Login screen.** SDDM closes its window as soon as it accepts the password, so the door opens ajar while checking it and never opens fully. With several monitors, the door appears on the primary one and the others show the wallpaper. The keyboard file only works if SDDM uses Xorg, which is the norm on Arch; with `DisplayServer=wayland` you have to tell its compositor.

**Displays.** The options depend on what each monitor declares. Variable refresh rate also depends on the graphics card and the cable: over HDMI, Intel does not provide it and NVIDIA only with HDMI 2.1 screens. Hyprland versions before 0.57 do not say whether a screen supports it; on those, Settings finds out when you choose «Siempre» (always) and sees it does not turn on. The RGB range depends on the driver: AMD and Intel offer it and NVIDIA does not. HDR and color profiles are not managed from Settings; you can set them in `user.lua`.

**External monitor brightness.** The monitor decides: it has to support DDC/CI and have it enabled in its menu. Each command takes a few hundredths of a second and many apply the change in jumps, so dragging is not as smooth as on a laptop. They are not dimmed on inactivity: if one did not respond on your return, it would stay dark. They turn off with the others after 8 minutes.

**Monitors with different refresh rates.** The interface moves its animations at the pace of the primary monitor. With one at 60 Hz and another at 144 Hz they look equally even on both, but the fast one does not use all its frames. With a single monitor, or several identical ones, they run at full frequency.

**SVG as wallpaper** is not supported: it is skipped, and you are told so.

**Language.** The interface, the installer and the command messages are in Spanish only; the documentation is available in Spanish and English. Dolphin uses the system language.
