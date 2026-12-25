// Plissé: interfaz de escritorio. Un solo proceso dibuja el fondo, la barra y todas las pantallas.
//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
// Cada menú, aviso o indicador es una ventana, y Qt reescribe toda su caché de sombreadores en el disco al cerrarse una.
// Sin ella guarda cada sombreador por separado y una sola vez.
//@ pragma Env QSG_RHI_DISABLE_DISK_CACHE=1
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.core
import qs.surfaces

ShellRoot {
    id: root
    settings.watchFiles: Quickshell.env("PLISSE_DEV") === "1"

    Backdrop {}
    Bar {}
    Gallery {}
    Launcher {}
    Clipboard {}
    Settings {}
    Control {}
    Player {}
    Performance {}
    Energy {}
    Notifications {}
    Session {}
    Trial {}
    Osd {}
    Capture {}
    Files {}
    FilesTab {}
    Toasts {}

    readonly property var surfaces: ({
        gallery: "Galería de fondos",
        clipboard: "Portapapeles",
        launcher: "Aplicaciones",
        settings: "Ajustes",
        control: "Tocador",
        player: "Reproductor",
        performance: "Rendimiento",
        energy: "Perfil de energía",
        notifications: "Notificaciones",
        session: "Salir, suspender o apagar"
    })
    // QML no crea `Power` hasta que alguien lo nombra, y sin eso el perfil elegido no volvería al encender el equipo.
    Timer { running: true; interval: 1200; onTriggered: Power.look() }
    IpcHandler {
        target: "ui"
        function settings(section: string): void {
            const inside = { bluetooth: "network", alerts: "sound", touchpad: "keys" }[section];     // son pestañas de otra
            inside ? Ui.settings(inside, section) : Ui.settings(section);
        }
    }
    // `plisse lock` cuenta que bloquea, para que los avisos esperen.
    IpcHandler {
        target: "lock"
        function watch(pid: int): void { Notifs.guardLock(pid); }
    }
    // Mandos del reproductor: las teclas multimedia y `plisse media` llegan aquí.
    readonly property var controls: ({
        toggle: { text: "Reproducir o pausar", run: () => Media.toggle() },
        next: { text: "Pista siguiente", run: () => Media.next() },
        previous: { text: "Pista anterior", run: () => Media.previous() },
        stop: { text: "Detener", run: () => Media.stop() }
    })
    Instantiator {
        model: Object.keys(root.controls)
        GlobalShortcut {
            required property string modelData
            appid: "plisse"
            name: "media-" + modelData
            description: root.controls[modelData].text
            onPressed: root.controls[modelData].run()
        }
    }
    // Teclas de volumen y brillo: pasan por aquí para conservar el equilibrio entre los dos lados, para
    // actuar en la pantalla que se está usando y para no lanzar un programa en cada repetición.
    readonly property var levels: ({
        "audio-up": { text: "Subir volumen", run: () => Audio.nudge(1) },
        "audio-down": { text: "Bajar volumen", run: () => Audio.nudge(-1) },
        "audio-mute": { text: "Silenciar", run: () => Audio.toggle() },
        "audio-mic-up": { text: "Subir micrófono", run: () => Audio.nudgeMic(1) },
        "audio-mic-down": { text: "Bajar micrófono", run: () => Audio.nudgeMic(-1) },
        "audio-mic-mute": { text: "Silenciar micrófono", run: () => Audio.toggleMic() },
        "brightness-up": { text: "Subir brillo", run: () => Brightness.nudge(1) },
        "brightness-down": { text: "Bajar brillo", run: () => Brightness.nudge(-1) }
    })
    Instantiator {
        model: Object.keys(root.levels)
        GlobalShortcut {
            required property string modelData
            appid: "plisse"
            name: modelData
            description: root.levels[modelData].text
            onPressed: root.levels[modelData].run()
        }
    }
    IpcHandler {
        target: "media"
        function run(what: string): string {
            if (!Media.active)
                return "Nada sonando";
            root.controls[what].run();
            return "";
        }
        // Fuentes: «auto» sigue a lo que suene; con un nombre, se queda en esa.
        function sources(): string { return JSON.stringify({ automatic: Media.automatic, items: Media.players.map(p => ({ id: Media.app(p), name: p.identity, playing: p.isPlaying, current: p === Media.player })) }); }
        function source(what: string): string {
            const low = what.toLowerCase();
            const found = Media.players.find(p => [Media.app(p), p.identity].some(n => n.toLowerCase() === low)) ?? Media.players.find(p => p.identity.toLowerCase().includes(low));
            if (what !== "auto" && !found) return `No hay ninguna fuente «${what}»`;
            Media.pick(what === "auto" ? null : found);
            return "";
        }
        function status(): string {
            return JSON.stringify(Media.active ? { playing: Media.playing, title: Media.title, artist: Media.artist, album: Media.album, source: Media.source } : {});
        }
    }
    // Cada pantalla se abre con un atajo global (Hyprland) o con `plisse open <nombre>`.
    Instantiator {
        model: Object.keys(root.surfaces)
        Scope {
            id: entry
            required property string modelData
            GlobalShortcut {
                appid: "plisse"
                name: entry.modelData
                description: root.surfaces[entry.modelData]
                onPressed: Ui.toggle(entry.modelData)
            }
            IpcHandler {
                target: entry.modelData
                function toggle(): void { Ui.toggle(entry.modelData); }
                function open(): void { Ui.show(entry.modelData); }
                function close(): void { if (Ui.open === entry.modelData) Ui.hide(); }
            }
        }
    }
}
