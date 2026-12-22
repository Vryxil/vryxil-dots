-- Variables de entorno de la sesión.

-- ~/.local/bin no siempre está en el PATH de una sesión gráfica.
local path, own = os.getenv("PATH") or "/usr/local/bin:/usr/bin", os.getenv("HOME") .. "/.local/bin"
if not (":" .. path .. ":"):find(":" .. own .. ":", 1, true) then
    hl.env("PATH", own .. ":" .. path)
end

hl.env("XCURSOR_THEME", "breeze_cursors")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

-- Qt: el complemento de KDE lee kdeglobals (colores, iconos y tipografía) y atiende los cambios en vivo.
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "kde")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")

-- Fuera de Plasma, Dolphin necesita saber qué menú de aplicaciones usar para «Abrir con».
if not os.getenv("XDG_MENU_PREFIX") then
    hl.env("XDG_MENU_PREFIX", "arch-")
end

hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
