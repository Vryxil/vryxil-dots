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

    // En muchos paneles un valor cercano a 0 apaga la luz del todo: el extremo inferior es el 1 % del máximo.
    // Mismo suelo y misma curva (exponente 3) que lib/plisse/brightness.sh, que atiende las teclas.
    // `value` va de 0,01 a 1, así que en el mínimo se lee «1» y no «0»: tenue, pero encendida.
    readonly property int floor: Math.ceil(max / 100)
    readonly property real low: Math.cbrt(floor / max)
    readonly property real least: 0.01
    function toRaw(v: real): int {
        const part = Math.max(0, (v - least) / (1 - least));
        return Math.max(floor, Math.min(max, Math.round(max * Math.pow(low + (1 - low) * part, 3))));
    }
    function fromRaw(raw: int): real {
        const part = low < 1 ? (Math.cbrt(raw / max) - low) / (1 - low) : 1;
        return least + (1 - least) * Math.max(0, Math.min(1, part));
    }
    // Los paneles con pocos niveles necesitan un paso mayor para pasar al siguiente.
    readonly property real step: Math.max(0.05, 0.6 * (fromRaw(floor + 1) - least))

    function set(v: real): void {
        value = Math.max(least, Math.min(1, v));
        if (writer.running)
            writer.again = true;
        else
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
        property bool again: false
        command: ["brightnessctl", "-q", "-d", root.device.split("/").pop(), "set", String(root.toRaw(root.value))]
        // Lo que se haya movido mientras escribía se aplica al terminar: el último valor nunca se pierde.
        onExited: if (again) { again = false; running = true; }
    }
    FileView {
        path: root.device ? root.device + "/brightness" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: if (!writer.running) root.value = root.fromRaw(parseInt(text()) || 0)
    }
}
