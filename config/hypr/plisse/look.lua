-- Forma y profundidad. Los colores llegan después, en generated/theme.lua.
--
-- La interfaz de Plissé firma sus hojas con una esquina amplia y tres discretas.
-- Hyprland 0.57 solo admite un radio por ventana; las versiones posteriores
-- aceptan uno por esquina y puedes activarlo en user.lua:
--   hl.config({ decoration = { rounding = { top_left = 12, top_right = 12, bottom_left = 12, bottom_right = 34 } } })

hl.config({
    general = {
        layout           = "dwindle",
        gaps_in          = 6,
        gaps_out         = { top = 10, right = 14, bottom = 14, left = 14 },
        gaps_workspaces  = 40,          -- el lomo entre un escritorio y el siguiente al pasar la página
        float_gaps       = 14,
        border_size      = 1,
        resize_on_border = true,
        extend_border_grab_area = 12,
        snap = { enabled = true, respect_gaps = true },
    },

    decoration = {
        rounding       = 14,
        rounding_power = 2.4,

        -- Superficies opacas: sin desenfoque ni transparencias que la GPU tenga que recalcular.
        blur = { enabled = false },

        shadow = {
            enabled      = true,
            range        = 34,
            render_power = 3,
            offset       = { 0, 12 },
            scale        = 0.97,
        },

        dim_special = 0.35,
        dim_around  = 0.35,

        -- Las ventanas son tela: al arrastrarlas se mecen un instante y se asientan.
        wobble = {
            mesh      = 10,
            stiffness = 260,
            damping   = 19,
            intensity = 0.13,
        },
    },

    dwindle = { preserve_split = true },

    misc = {
        disable_hyprland_logo      = true,
        disable_splash_rendering   = true,
        force_default_wallpaper    = 0,
        focus_on_activate          = true,
        animate_manual_resizes     = false,
        key_press_enables_dpms     = true,
        mouse_move_enables_dpms    = true,
        allow_session_lock_restore = true,
        lockdead_screen_delay      = 5000,     -- un equipo que despierta despacio no da el bloqueo por muerto
        font_family                = "Hanken Grotesk",
    },

    ecosystem = { no_update_news = true },
    cursor    = { inactive_timeout = 6 },
})
