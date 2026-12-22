pragma Singleton

// ¿El touchpad usa desplazamiento natural? En las listas da igual, porque la hoja sigue a los dedos,
// pero en un volumen «subir los dedos» tiene que ser subir. Qt no lo cuenta, así que se pregunta a Hyprland.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    property bool natural: false
    Process {
        id: ask
        running: true
        command: ["hyprctl", "getoption", "input:touchpad:natural_scroll"]
        stdout: StdioCollector { onStreamFinished: natural = /(bool|int): *(true|1)\b/.test(text) }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event: var): void { if (event.name === "configreloaded") ask.running = true; }
    }
}
