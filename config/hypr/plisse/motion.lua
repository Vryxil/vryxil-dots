-- Movimiento. La misma idea que en la interfaz: abrir es desplegar, cerrar es plegar.

hl.curve("unfold", { type = "bezier", points = { { 0.16, 1.00 }, { 0.30, 1.00 } } })
hl.curve("fold",   { type = "bezier", points = { { 0.60, 0.00 }, { 0.80, 0.20 } } })
hl.curve("glide",  { type = "bezier", points = { { 0.22, 0.90 }, { 0.24, 1.00 } } })
hl.curve("linear", { type = "bezier", points = { { 0.00, 0.00 }, { 1.00, 1.00 } } })
-- Amortiguación 0.78: un único gesto de asentamiento, sin rebote visible.
hl.curve("cloth",  { type = "spring", mass = 1, stiffness = 190, damping = 21.5 })
hl.curve("page",   { type = "spring", mass = 1, stiffness = 150, damping = 21 })

local levels = {
    full = {
        { leaf = "global",            speed = 5,   bezier = "glide" },
        { leaf = "windowsIn",         speed = 6,   spring = "cloth",  style = "gnomed" },
        { leaf = "windowsOut",        speed = 2.6, bezier = "fold",   style = "gnomed" },
        { leaf = "windowsMove",       speed = 6,   spring = "cloth" },
        { leaf = "fadeIn",            speed = 2.4, bezier = "glide" },
        { leaf = "fadeOut",           speed = 2.2, bezier = "fold" },
        { leaf = "fadeSwitch",        speed = 3,   bezier = "glide" },
        { leaf = "fadeShadow",        speed = 5,   bezier = "glide" },
        { leaf = "fadeDim",           speed = 4,   bezier = "glide" },
        { leaf = "border",            speed = 9,   bezier = "glide" },
        { leaf = "layersIn",          speed = 4,   bezier = "unfold", style = "popin 94%" },
        { leaf = "layersOut",         speed = 2,   bezier = "fold",   style = "popin 96%" },
        { leaf = "workspaces",        speed = 6,   spring = "page",   style = "slidefade 22%" },
        { leaf = "specialWorkspace",  speed = 6,   spring = "cloth",  style = "slidefadevert 30%" },
        { leaf = "monitorAdded",      speed = 6,   bezier = "unfold" },
    },
    calm = {
        { leaf = "global",            speed = 2.4, bezier = "glide" },
        { leaf = "windowsIn",         speed = 2.4, bezier = "unfold", style = "popin 97%" },
        { leaf = "windowsOut",        speed = 1.6, bezier = "fold",   style = "popin 98%" },
        { leaf = "windowsMove",       speed = 2.6, bezier = "unfold" },
        { leaf = "layersIn",          speed = 2,   bezier = "glide",  style = "fade" },
        { leaf = "layersOut",         speed = 1.4, bezier = "fold",   style = "fade" },
        { leaf = "border",            speed = 4,   bezier = "glide" },
        { leaf = "workspaces",        speed = 2.6, bezier = "unfold", style = "fade" },
        { leaf = "specialWorkspace",  speed = 2.6, bezier = "unfold", style = "fade" },
    },
}

-- Nivel elegido en Ajustes › Apariencia: "full", "calm" o "none".
function plisse.motion(level)
    -- Cada escritorio llega desde donde está: uno mayor, por la derecha; uno menor, por la izquierda. Con `wraparound`
    -- Hyprland lo invierte entre el primero y el último, que con solo dos abiertos es siempre.
    hl.config({ animations = { enabled = level ~= "none", workspace_wraparound = false } })
    for _, animation in ipairs(levels[level] or {}) do
        animation.enabled = true
        hl.animation(animation)
    end
end

plisse.motion("full")
