pragma Singleton

// El touchpad: con qué se desplaza y en qué sentido. Lo que vale es lo que dice Hyprland, que cuenta también lo de user.lua.
// En las listas el sentido da igual, porque la hoja sigue a los dedos, pero en un volumen «subir los dedos» tiene que ser subir.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root
    property bool natural: false
    property bool edge: false
    property bool present: true         // hasta que se sepa, no se dice que falta
    property var pinned: []             // lo que fija user.lua
    property string failure: ""
    property var queue: []              // cambios que esperan su turno: [ajuste, valor]

    function scan(): void { ask.running = true; look.running = true; }
    function choose(name: string, value: var): void {
        if (name === "natural")
            natural = value;
        else
            edge = value === "edge";
        failure = "";
        queue = [...queue.filter(q => q[0] !== name), [name, name === "natural" ? (value ? "on" : "off") : value]];
        step();
    }
    function step(): void {
        if (job.running)
            return;
        if (!queue.length) {
            ask.running = true;
            return;
        }
        job.command = [Config.bin, "touchpad", ...queue[0]];
        queue = queue.slice(1);
        job.running = true;
    }

    Process {
        id: ask
        running: true
        command: ["hyprctl", "--batch", "getoption input:touchpad:natural_scroll ; getoption input:scroll_method"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (job.running || root.queue.length)
                    return;             // aún falta aplicar lo último que se ha pedido
                root.natural = /(bool|int): *(true|1)\b/.test(text);
                root.edge = /str: *"?edge\b/.test(text);
            }
        }
    }
    Process {
        id: look
        command: [Config.bin, "touchpad", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const now = JSON.parse(text);
                    root.present = now.present;
                    root.pinned = now.pinned;
                } catch (e) {}
            }
        }
    }
    Process {
        id: job
        stderr: StdioCollector { id: err }
        onExited: code => { if (code) root.failure = err.text.trim().replace(/^plisse: /, "") || "No se ha podido hacer el cambio."; }
        onRunningChanged: if (!running) Qt.callLater(root.step)
    }
    // También se cambia con `plisse touchpad`. El archivo se escribe un momento antes de que Hyprland lo aplique.
    readonly property string chosen: JSON.stringify(Config.data.touchpad ?? {})
    onChosenChanged: late.restart()
    Timer { id: late; interval: 250; onTriggered: ask.running = true }
    Connections {
        target: Hyprland
        function onRawEvent(event: var): void { if (event.name === "configreloaded") ask.running = true; }
    }
}
