-- Teclado, ratón y panel táctil. La distribución del teclado se define en user.lua.

hl.config({
    input = {
        follow_mouse       = 1,
        repeat_rate        = 34,
        repeat_delay       = 280,
        numlock_by_default = true,
        -- El sentido y el método se eligen en Ajustes › Atajos y touchpad (generated/touchpad.lua).
        touchpad = {
            natural_scroll       = true,
            tap_to_click         = true,
            disable_while_typing = true,
            scroll_factor        = 0.7,
        },
    },
    binds = {
        workspace_back_and_forth         = 0,
        hide_special_on_workspace_change = true,
    },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
hl.gesture({ fingers = 3, direction = "vertical", action = "special", workspace_name = "cajon" })
