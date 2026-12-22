-- Tus ajustes personales de Hyprland. Plissé crea este archivo una sola vez y
-- no vuelve a tocarlo. Se carga al final, así que lo de aquí siempre manda.

hl.config({
    input = {
        kb_layout  = "@KB_LAYOUT@",
        kb_variant = "@KB_VARIANT@",
    },
})

-- Lo que abren SUPER + Intro y SUPER + E se elige en Ajustes › Aplicaciones. Si lo fijas aquí, manda esto:
-- plisse.terminal = "kitty"
-- plisse.files    = "dolphin"

-- Un atajo propio:
-- hl.bind("SUPER + B", hl.dsp.exec_cmd("firefox"), { description = "Navegador" })
