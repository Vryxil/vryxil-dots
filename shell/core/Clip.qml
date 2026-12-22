pragma Singleton

// Historial del portapapeles (lo guarda `plisse clip`, sobre cliphist).
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var entries: []
    property bool paused: false
    property bool loading: lister.running
    property string error: ""
    property var details: ({})      // contenido completo de lo que se va mirando

    function refresh(): void { details = {}; lister.running = true; }
    function look(id: string): void {
        if (id && !details[id] && !viewer.running) {
            viewer.command = [Config.bin, "clip", "show", id];
            viewer.running = true;
        } else if (id && !details[id]) {
            viewer.next = id;
        }
    }
    function use(id: string, paste: bool): void { run([paste ? "paste" : "copy", id]); }
    function remove(id: string): void {
        entries = entries.filter(e => e.id !== id);
        run(["delete", id]);
    }
    function wipe(): void { entries = []; details = {}; run(["wipe"]); }
    function pause(on: bool): void { paused = on; run(["pause", on ? "on" : "off"]); }
    function persist(where: string): void { run(["persist", where]); }
    function run(args: var): void { Quickshell.execDetached([Config.bin, "clip", ...args]); }

    Process {
        id: lister
        command: [Config.bin, "clip", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    root.entries = data.entries;
                    root.paused = data.paused;
                    root.error = "";
                } catch (e) {}
            }
        }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim().replace(/^plisse: /, "") }
    }
    Process {
        id: viewer
        property string next: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    root.details = Object.assign({}, root.details, { [d.id]: d });
                } catch (e) {}
            }
        }
        onExited: if (next) { const id = next; next = ""; root.look(id); }
    }
}
