-- Reglas de ventanas y capas.

hl.window_rule({ name = "plisse-sin-maximizar", match = { class = ".*" }, suppress_event = "maximize" })

-- Arreglo conocido para arrastres de XWayland.
hl.window_rule({
    name     = "plisse-arrastre-xwayland",
    match    = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- Diálogos y utilidades: flotan centrados y nunca son más grandes que la pantalla, tampoco en un portátil pequeño.
for i, match in ipairs({
    { modal = true },
    { class = "^(org\\.pulseaudio\\.pavucontrol|nm-connection-editor|blueman-manager|org\\.kde\\.polkit.*|xdg-desktop-portal.*)$" },
    { title = "^(Abrir archivo|Guardar como|Open File|Save As|Propiedades de .*|Copiando.*|Moviendo.*|Progress Dialog.*)$" },
}) do
    hl.window_rule({ name = "plisse-dialogo-" .. i, match = match, float = true, center = true, max_size = { "monitor_w*0.92", "monitor_h*0.86" } })
end

-- Vídeo en miniatura: flota, se queda a la vista y conserva la proporción.
hl.window_rule({
    name  = "plisse-pip",
    match = { title = "^(Picture-in-Picture|Imagen en imagen|Picture in picture)$" },
    float = true, pin = true, keep_aspect_ratio = true, size = { "monitor_w*0.26", "monitor_w*0.146" },
    move  = { "monitor_w-window_w-24", "monitor_h-window_h-24" },
})

-- La interfaz de Plissé trae su propia coreografía: Hyprland no la anima encima.
hl.layer_rule({ name = "plisse-capas", match = { namespace = "^plisse-.*$" }, no_anim = true })

-- El recuadro para elegir una zona se va de golpe: si se desvaneciera, saldría en la captura.
hl.layer_rule({ name = "plisse-seleccion", match = { namespace = "^selection$" }, no_anim = true })

-- El portapapeles no aparece al compartir pantalla.
hl.layer_rule({ name = "plisse-privado", match = { namespace = "^plisse-clipboard$" }, no_screen_share = true })
