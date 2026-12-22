// Plissé: interfaz de escritorio. Un solo proceso dibuja el fondo, la barra y todas las pantallas.
//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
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
    Session {}
    Trial {}
    Osd {}
    Toasts {}

    readonly property var surfaces: ({
        gallery: "Galería de fondos",
        clipboard: "Portapapeles",
        launcher: "Aplicaciones",
        settings: "Ajustes",
        control: "Tocador",
        session: "Salir, suspender o apagar"
    })
    IpcHandler {
        target: "ui"
        function settings(section: string): void { Ui.settings(section); }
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
