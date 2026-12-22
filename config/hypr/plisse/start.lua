-- Lo que arranca con la sesión. `hyprland.start` solo se emite una vez, así que
-- recargar la configuración no duplica procesos; además, cada pieza comprueba
-- por su cuenta que no haya otra instancia.

hl.on("hyprland.start", function()
    hl.exec_cmd(plisse.bin .. " session")
    hl.exec_cmd(plisse.bin .. " clip watch")
    -- Ventana que pide la contraseña de administrador, salvo que ya haya otra en marcha.
    hl.exec_cmd("! pgrep -u $(id -u) -x 'hyprpolkitagent|polkit-.*|lxqt-policykit.*|lxpolkit|mate-polkit' >/dev/null && [ -x /usr/lib/hyprpolkitagent/hyprpolkitagent ] && exec /usr/lib/hyprpolkitagent/hyprpolkitagent")
    hl.exec_cmd("command -v hypridle >/dev/null && ! pgrep -x -u $(id -u) hypridle >/dev/null && exec hypridle -c '" .. plisse.config .. "/hypridle.conf'")
end)
