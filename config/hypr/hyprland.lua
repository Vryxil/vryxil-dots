-- Plissé · Hyprland
--
-- Este archivo solo carga módulos. Para tus cambios usa user.lua, que se carga
-- al final y que las actualizaciones nunca tocan.

require("plisse.init")

local ok, err = pcall(require, "user")
if not ok and not tostring(err):find("not found", 1, true) then
    hl.exec_cmd("notify-send 'Plissé' 'Hay un error en ~/.config/hypr/user.lua'")
end
