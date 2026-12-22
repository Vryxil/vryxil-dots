pragma Singleton

// Brillo de la pantalla integrada. Se vigila el archivo del kernel, sin sondeos;
// si no hay retroiluminación (sobremesa), `available` es falso y nada lo muestra.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property string device: ""
    property int max: 1
    property real value: 0
    readonly property bool available: device !== ""

    function set(v: real): void {
        value = Math.max(0.02, Math.min(1, v));
        if (!writer.running)
            writer.running = true;
    }

    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/backlight/*; do [ -e \"$d/brightness\" ] && echo \"$d $(cat \"$d/max_brightness\")\" && break; done; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [path, max] = text.trim().split(" ");
                if (path) {
                    root.max = parseInt(max) || 1;
                    root.device = path;
                }
            }
        }
    }
    Process {
        id: writer
        command: ["brightnessctl", "-q", "-e4", "set", Math.round(root.value * 100) + "%"]
    }
    FileView {
        path: root.device ? root.device + "/brightness" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        // brightnessctl usa una curva de exponente 4: aquí se deshace para mostrar lo mismo que se pide.
        onLoaded: root.value = Math.pow((parseInt(text()) || 0) / root.max, 1 / 4)
    }
}
