pragma Singleton

// Bluetooth para la barra, el tocador y Ajustes.
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

Singleton {
    id: root
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false
    readonly property bool card: adapter !== null || (Link.bluetooth?.card ?? false)
    readonly property bool blocked: Link.bluetooth?.blocked === "hard"
    readonly property var devices: adapter?.devices?.values ?? []
    readonly property var linked: devices.filter(d => d.connected)
    property bool turning: false        // encendiéndose
    readonly property string icon: on ? "bluetooth" : "bluetooth-off"
    readonly property string note: turning ? "Encendiendo…" : !on ? "Apagado" : linked.length > 1 ? linked.length + " dispositivos" : linked.length ? linked[0].name : "Sin dispositivos"

    property var wish: null             // lo último pedido mientras `plisse link` estaba con otra orden
    Connections { target: Link; function onBusyChanged(): void { if (!Link.busy && root.wish !== null) Qt.callLater(root.resume); } }
    function resume(): void { const want = wish; wish = null; if (want !== null) set(want); }

    function set(want: bool): void {
        if (turning) return;
        // Se apaga ya. Lo que sigue lo bloquea, que es lo que hace que siga apagado al reiniciar.
        if (!want && adapter) adapter.enabled = false;
        if (Link.busy) { wish = want; return; }
        if (!want) { Link.run(["bluetooth", "off"]); return; }
        // Quickshell no enciende un adaptador bloqueado ni arranca el servicio, y no avisa. `plisse` sí.
        turning = Link.run(["bluetooth", "on"], ok => {
            turning = false;
            if (ok) late.start();
            else Ui.settings("network", "bluetooth");       // allí se lee qué ha pasado
        });
    }
    function toggle(): void { set(wish !== null ? !wish : !on); }
    // Si lo enciende otro programa, lo que se sabía de su bloqueo ya no vale.
    onOnChanged: if (on && !turning && Link.bluetooth?.blocked) Link.scan()
    // Si el servicio arrancó después que la interfaz, Quickshell no lo verá nunca: hay que empezar de nuevo.
    Timer {
        id: late
        interval: 2500
        onTriggered: if (!root.adapter) Quickshell.execDetached(["sh", "-c", '"$1" shell restart && "$1" open settings bluetooth', "sh", Config.bin])
    }

    function glyph(icon: string): string {
        const kinds = [["audio", "headphones"], ["phone", "phone"], ["keyboard", "keyboard"], ["mouse", "mouse"], ["tablet", "mouse"], ["gaming", "gamepad"], ["computer", "display"], ["video", "display"]];
        return kinds.find(k => (icon ?? "").includes(k[0]))?.[1] ?? "bluetooth";
    }

    // ------------------------------------------------ emparejar
    property bool open: false           // la página está a la vista: solo entonces hay agente
    property string working: ""         // dispositivo que se está emparejando
    property var questions: []          // [{ event: "ask"|"show", device, kind, code }], de más antigua a más nueva
    readonly property var question: questions[0] ?? null
    property var faults: ({})           // ruta → qué ha fallado
    readonly property bool agent: helper.running
    onOpenChanged: if (!open) { questions = []; working = ""; faults = {}; }

    function fault(device: string, text: string): void { faults = Object.assign({}, faults, { [device]: text }); }
    function pair(device: var): void {
        fault(device.dbusPath, "");
        working = device.dbusPath;
        if (helper.running) tell({ pair: device.dbusPath });
        else device.pair();             // sin agente sirve para lo que no pide código: auriculares, ratones…
    }
    function settle(device: string): void { questions = questions.filter(q => device && q.device !== device); }
    function answer(device: string, value: var): void { settle(device); tell({ device: device, answer: value }); }
    function cancel(device: string): void { settle(device); working = ""; tell({ cancel: device }); }
    function tell(what: var): void { helper.write(JSON.stringify(what) + "\n"); }

    Process {
        id: helper
        running: root.open && root.on && (Link.bluetooth?.agent ?? false)
        command: [Config.bin, "link", "agent"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let m; try { m = JSON.parse(line); } catch (e) { return; }
                root.settle(m.device);
                if (m.event === "ask" || m.event === "show") { root.questions = [...root.questions, m]; return; }
                if (m.event === "end") return;
                if (root.working === m.device) root.working = "";
                if (m.event === "error") root.fault(m.device, m.text);
                else if (!m.connected) root.fault(m.device, "Emparejado. No ofrece nada a lo que conectarse ahora.");
            }
        }
    }
}
