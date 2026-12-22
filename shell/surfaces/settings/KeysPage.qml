// Atajos reales, leídos de Hyprland: incluye los que haya añadido el usuario.
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.core
import qs.design

Page {
    id: root
    title: "Atajos"
    lead: "Los que están activos ahora. Se cambian en ~/.config/hypr/user.lua."
    property var binds: []
    property string failure: ""

    function pretty(b: var): string {
        const mods = [[64, "Super"], [4, "Ctrl"], [8, "Alt"], [1, "Mayús"]].filter(m => b.modmask & m[0]).map(m => m[1]);
        const names = { left: "←", right: "→", up: "↑", down: "↓", Return: "↵", space: "Espacio", comma: ",", Escape: "Esc", BackSpace: "Retroceso", Print: "ImprPant", mouse_down: "Rueda ↓", mouse_up: "Rueda ↑", "mouse:272": "Clic", "mouse:273": "Clic der.",
            XF86AudioRaiseVolume: "Vol +", XF86AudioLowerVolume: "Vol −", XF86AudioMute: "Silencio", XF86AudioMicMute: "Micro", XF86MonBrightnessUp: "Brillo +", XF86MonBrightnessDown: "Brillo −", XF86AudioPlay: "Play", XF86AudioPause: "Pausa", XF86AudioNext: "Siguiente", XF86AudioPrev: "Anterior", XF86AudioStop: "Detener" };
        return [...mods, names[b.key] ?? (b.key.length === 1 ? b.key.toUpperCase() : b.key)].join(" ");
    }
    Process {
        running: true
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.binds = JSON.parse(text).filter(b => b.has_description || b.description); }
                catch (e) { root.failure = "Hyprland no respondió: abre esta página dentro de la sesión."; }
            }
        }
    }
    T { visible: root.failure !== "" && root.binds.length === 0; color: Theme.ink2; text: root.failure }
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 36
        rowSpacing: 9
        Repeater {
            model: root.binds
            RowLayout {
                id: row
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 100
                spacing: 12
                T { Layout.fillWidth: true; text: row.modelData.description; color: Theme.ink2 }
                Kbd { keys: root.pretty(row.modelData) }
            }
        }
    }
}
