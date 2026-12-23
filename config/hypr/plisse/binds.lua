-- Atajos. Las pantallas de Plissé se abren por atajo global (sin lanzar procesos),
-- así que responden al instante.

local mod = "SUPER"

local function bind(keys, action, description, flags)
    flags = flags or {}
    flags.description = description
    hl.bind(keys, action, flags)
end

local function open(name) return hl.dsp.global("plisse:" .. name) end
local function run(args) return hl.dsp.exec_cmd(plisse.bin .. " " .. args) end
-- Se evalúa al pulsar, para respetar lo que diga user.lua.
local function app(key) return function() hl.dispatch(hl.dsp.exec_cmd(plisse[key])) end end

-- Plissé
bind(mod .. " + W",             open("gallery"),    "Galería de fondos")
bind(mod .. " + V",             open("clipboard"),  "Portapapeles")
bind(mod .. " + space",         open("launcher"),   "Aplicaciones")
bind(mod .. " + comma",         open("settings"),   "Ajustes")
bind(mod .. " + A",             open("control"),    "Tocador: calendario, interruptores y sonido")
bind(mod .. " + R",             open("player"),     "Reproductor")
bind(mod .. " + P",             open("performance"), "Rendimiento del equipo")
bind(mod .. " + K",             open("energy"),     "Perfil de energía")
bind(mod .. " + N",             open("notifications"), "Notificaciones")
bind(mod .. " + Escape",        open("session"),    "Salir, suspender o apagar")
bind(mod .. " + L",             run("lock"),        "Bloquear")
bind(mod .. " + SHIFT + W",     run("wallpaper random"), "Fondo al azar")
bind(mod .. " + SHIFT + T",     run("theme toggle"),     "Cambiar entre claro y oscuro")
bind(mod .. " + SHIFT + BackSpace", run("display revert"), "Deshacer una prueba de pantalla", { locked = true })
bind(mod .. " + SHIFT + R",     hl.dsp.exec_cmd("hyprctl reload; " .. plisse.bin .. " shell restart"), "Recargar el escritorio")

-- Aplicaciones
bind(mod .. " + Return",        app("terminal"),    "Terminal")
bind(mod .. " + E",             app("files"),       "Archivos")

-- Ventanas
bind(mod .. " + Q",             hl.dsp.window.close(),                              "Cerrar ventana")
bind(mod .. " + F",             hl.dsp.window.fullscreen({ mode = "fullscreen" }),  "Maximizar")
bind(mod .. " + M",             hl.dsp.window.fullscreen({ mode = "maximized" }),   "Ampliar sin tapar la barra")
bind(mod .. " + T",             hl.dsp.window.float({ action = "toggle" }),         "Flotar o encajar")
bind(mod .. " + SHIFT + P",     hl.dsp.window.pin(),                                "Fijar en todos los escritorios")
bind(mod .. " + J",             hl.dsp.layout("togglesplit"),                       "Cambiar el sentido de la división")
bind(mod .. " + G",             hl.dsp.group.toggle(),                              "Agrupar ventanas")
bind(mod .. " + Tab",           hl.dsp.group.next(),                                "Siguiente del grupo")

local arrows = { left = "a la izquierda", right = "a la derecha", up = "arriba", down = "abajo" }
local grow = { left = { -48, 0 }, right = { 48, 0 }, up = { 0, -48 }, down = { 0, 48 } }
for key, where in pairs(arrows) do
    bind(mod .. " + " .. key,             hl.dsp.focus({ direction = key }),       "Foco " .. where)
    bind(mod .. " + SHIFT + " .. key,     hl.dsp.window.move({ direction = key }), "Mover " .. where)
    bind(mod .. " + CTRL + " .. key,      hl.dsp.window.resize({ x = grow[key][1], y = grow[key][2], relative = true }),
         "Redimensionar " .. where, { repeating = true })
end
bind(mod .. " + mouse:272", hl.dsp.window.drag(),   "Arrastrar ventana",     { mouse = true })
bind(mod .. " + mouse:273", hl.dsp.window.resize(), "Redimensionar ventana", { mouse = true })

-- Escritorios
for i = 1, 10 do
    local key = i % 10
    bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = i }),       "Escritorio " .. i)
    bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }), "Enviar al escritorio " .. i)
end
bind(mod .. " + mouse_down",   hl.dsp.focus({ workspace = "e+1" }), "Escritorio siguiente")
bind(mod .. " + mouse_up",     hl.dsp.focus({ workspace = "e-1" }), "Escritorio anterior")
bind(mod .. " + S",            hl.dsp.workspace.toggle_special("cajon"),              "Cajón")
bind(mod .. " + ALT + S",      hl.dsp.window.move({ workspace = "special:cajon" }),   "Guardar en el cajón")

-- Capturas: a la carpeta de imágenes y al portapapeles. Primero se retira la copia
-- de la anterior, que si no saldría en la foto.
local function capture(what)
    return function()
        hl.dispatch(open("capture"))
        hl.dispatch(run("capture " .. what))
    end
end
-- La zona espera a que se suelte Mayús. slurp 1.5 usa esa tecla para dibujar cuadrados y, si la ve soltarse
-- sin estar arrastrando, marca un recuadro falso desde la esquina de la pantalla hasta que se mueve el ratón.
-- Hyprland 0.55 no sabe decir qué teclas están pulsadas: ahí se abre sin esperar.
local shoot, down = capture("area"), hl.is_key_down or function() return false end
local function area()
    if down("Shift_L") or down("Shift_R") then
        hl.timer(area, { timeout = 10, type = "oneshot" })
    else
        shoot()
    end
end
bind("Print",          capture("screen"), "Capturar toda la pantalla")
bind("SHIFT + Print",  area,              "Capturar una zona")
bind(mod .. " + Print", capture("window"), "Capturar la ventana activa")
bind(mod .. " + C",    area,              "Capturar una zona")
-- Lo que envía la tecla de captura de muchos portátiles.
bind(mod .. " + SHIFT + S", area, "Capturar una zona")

-- Teclas multimedia (la interfaz muestra el indicador al detectar el cambio)
local held, locked = { locked = true, repeating = true }, { locked = true }
-- Van directas a la interfaz, sin lanzar ningún programa por pulsación. Si no está en marcha, se usa la
-- orden equivalente, para que las teclas nunca se queden mudas.
local function through(key, name, command, description, flags)
    bind(key, function()
        local up = #hl.get_layers({ namespace = "plisse-bar" }) > 0
        hl.dispatch(up and open(name) or hl.dsp.exec_cmd(command))
    end, description, { locked = true, repeating = flags.repeating })
end
-- El sonido, además, conserva así el equilibrio entre izquierda y derecha: `wpctl` iguala los dos lados.
local function sound(key, name, command, description, flags) through(key, "audio-" .. name, "wpctl " .. command, description, flags) end
sound("XF86AudioRaiseVolume",  "up",   "set-volume -l 1 @DEFAULT_AUDIO_SINK@ 4%+", "Subir volumen", held)
sound("XF86AudioLowerVolume",  "down", "set-volume @DEFAULT_AUDIO_SINK@ 4%-",      "Bajar volumen", held)
sound("XF86AudioMute",         "mute", "set-mute @DEFAULT_AUDIO_SINK@ toggle",     "Silenciar",     locked)
-- El micrófono, con las mismas teclas y Mayús.
sound("SHIFT + XF86AudioRaiseVolume", "mic-up",   "set-volume -l 1 @DEFAULT_AUDIO_SOURCE@ 4%+", "Subir micrófono", held)
sound("SHIFT + XF86AudioLowerVolume", "mic-down", "set-volume @DEFAULT_AUDIO_SOURCE@ 4%-",      "Bajar micrófono", held)
sound("SHIFT + XF86AudioMute",        "mic-mute", "set-mute @DEFAULT_AUDIO_SOURCE@ toggle",     "Silenciar micrófono", locked)
sound("XF86AudioMicMute",             "mic-mute", "set-mute @DEFAULT_AUDIO_SOURCE@ toggle",     "Silenciar micrófono", locked)
through("XF86MonBrightnessUp",   "brightness-up",   plisse.bin .. " brightness up",   "Subir brillo", held)
through("XF86MonBrightnessDown", "brightness-down", plisse.bin .. " brightness down", "Bajar brillo", held)
-- Las de reproducción van a la interfaz: actúan sobre lo mismo que muestra el reproductor.
for key, what in pairs({ Play = "toggle", Pause = "toggle", Next = "next", Prev = "previous", Stop = "stop" }) do
    local text = { toggle = "Reproducir o pausar", next = "Pista siguiente", previous = "Pista anterior", stop = "Detener" }
    bind("XF86Audio" .. key, open("media-" .. what), text[what], locked)
end
