pragma Singleton

// Lo que Quickshell no sabe de las radios: si están bloqueadas, si falta su servicio, las VPN y el modo avión.
// Lo averigua y lo cambia `plisse link`.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var data: null             // null hasta la primera respuesta
    readonly property var network: data?.network ?? null
    readonly property var bluetooth: data?.bluetooth ?? null
    readonly property bool wifiCard: data?.wifi?.card ?? false
    readonly property bool airplane: data?.airplane ?? false
    readonly property var vpn: data?.vpn ?? []
    readonly property var saved: data?.saved ?? []      // redes Wi-Fi guardadas, estén cerca o no
    property string failure: ""
    readonly property bool busy: job.running
    readonly property string task: job.running ? job.command.slice(2).join(" ") : ""
    Component.onCompleted: scan()

    function scan(): void { if (!look.running) look.running = true; }
    // Una orden cada vez: si aún hay otra en curso, no se amontonan.
    function run(args: var, after: var): bool {
        if (job.running) return false;
        failure = "";
        job.after = after ?? null;
        job.command = [Config.bin, "link", ...args];
        job.running = true;
        return true;
    }
    function setAirplane(on: bool): void { run(["airplane", on ? "on" : "off"]); }

    Process {
        id: look
        command: [Config.bin, "link", "status"]
        stdout: StdioCollector { onStreamFinished: { try { root.data = JSON.parse(text); } catch (e) {} } }
    }
    Process {
        id: job
        property var after: null
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code)
                root.failure = err.text.trim().replace(/^plisse: /, "") || "No se ha podido hacer el cambio.";
            after?.(code === 0);
            root.scan();
        }
    }
}
