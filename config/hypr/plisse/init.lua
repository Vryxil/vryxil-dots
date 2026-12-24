-- Punto de entrada de Plissé. Define la tabla global `plisse` y carga los módulos en orden.

local home = os.getenv("HOME")
local function xdg(var, default)
    local value = os.getenv(var)
    return value and value:sub(1, 1) == "/" and value or home .. default
end

plisse = {
    terminal = "kitty",
    files    = "dolphin",
    config   = xdg("XDG_CONFIG_HOME", "/.config") .. "/hypr/plisse",
    bin      = home .. "/.local/bin/plisse",
}

-- Carga un archivo escrito por Plissé (tema, pantallas). Se usa loadfile y no
-- require porque pueden no existir todavía y porque se aplican en vivo: no hace
-- falta que Hyprland recargue toda la configuración cada vez que cambian.
function plisse.generated(name)
    local chunk = loadfile(plisse.config .. "/generated/" .. name .. ".lua")
    if chunk then
        local ok, err = pcall(chunk)
        if not ok then print("plisse: " .. name .. ": " .. tostring(err)) end
        return ok
    end
    return false
end

require("plisse.env")
require("plisse.look")
require("plisse.motion")
require("plisse.input")
require("plisse.monitors")
require("plisse.rules")
require("plisse.binds")
require("plisse.start")

plisse.generated("theme")
plisse.generated("apps")
plisse.generated("touchpad")
