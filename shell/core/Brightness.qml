pragma Singleton

// Brillo de cada pantalla. La integrada se maneja por el núcleo, vigilando su archivo sin sondeos. Los
// monitores externos, por el cable de vídeo (DDC/CI), con `plisse ddc serve`: se abre al hacer falta,
// atiende la ráfaga entera de un arrastre y se cierra solo, así que en reposo no queda nada en marcha.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    // Cada pantalla que se puede regular, con la integrada primero.
    readonly property var lamps: [...(panel.ready ? [panel] : []), ...outside.instances.filter(l => l.ready)]
    // La que está en uso. Desde un monitor que no responde se sigue manejando la integrada, si la hay.
    readonly property var current: outside.instances.find(l => l.ready && l.output === Hyprland.focusedMonitor?.name) ?? (panel.ready ? panel : null)
    function of(output: string): var { return outside.instances.find(l => l.output === output) ?? (panel.ready && output === panel.output ? panel : null); }

    // Avisa al indicador. Al mover un deslizador no hace falta: el valor ya se está viendo.
    signal told(real value)
    property real quiet: 0
    function set(lamp: var, v: real): void { quiet = Date.now(); lamp?.put(v); }
    function nudge(steps: int): void {
        if (!current)
            refresh();                      // puede que el monitor estuviera dormido la última vez
        if (!current || !steps)
            return;
        set(current, current.value + steps * current.step);
        told(current.value);
    }

    component Lamp: QtObject {
        property string output
        property string name
        property string why: ""
        property bool ready: false
        property real value: 0
        property real step: 0.05
    }

    // ---------------------------------------------------------------- pantalla integrada
    property string device: ""
    property int max: 1
    // En muchos paneles un valor cercano a 0 apaga la luz del todo: el extremo inferior es el 1 % del máximo.
    // Mismo suelo y misma curva (exponente 3) que lib/plisse/brightness.sh, que atiende las teclas si la interfaz no está.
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
    readonly property Lamp panel: Lamp {
        output: Quickshell.screens.find(s => root.inner(s.name))?.name ?? ""
        name: "Portátil"
        ready: root.device !== ""
        // Los paneles con pocos niveles necesitan un paso mayor para pasar al siguiente.
        step: Math.max(0.05, 0.6 * (root.fromRaw(root.floor + 1) - root.least))
        function put(v: real): void {
            value = Math.max(root.least, Math.min(1, v));
            if (writer.running)
                writer.again = true;
            else
                writer.running = true;
        }
        onValueChanged: if (Date.now() - root.quiet > 600) root.told(value)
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
        command: ["brightnessctl", "-q", "-d", root.device.split("/").pop(), "set", String(root.toRaw(root.panel.value))]
        // Lo que se haya movido mientras escribía se aplica al terminar: el último valor nunca se pierde.
        onExited: if (again) { again = false; running = true; }
    }
    FileView {
        path: root.device ? root.device + "/brightness" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: if (!writer.running) root.panel.value = root.fromRaw(parseInt(text()) || 0)
    }

    // ---------------------------------------------------------------- monitores externos
    function inner(name: string): bool { return /^(eDP|LVDS|DSI)/.test(name); }
    readonly property var outer: Quickshell.screens.filter(s => !/^(eDP|LVDS|DSI|HEADLESS|WAYLAND|X11)/.test(s.name))
    Variants {
        id: outside
        model: root.outer
        Lamp {
            required property var modelData
            property int max: 100
            property int asked: -1          // pedido y aún sin confirmar por el monitor
            output: modelData.name
            name: modelData.model || modelData.name
            function put(v: real): void {
                value = Math.max(root.least, Math.min(1, v));
                asked = Math.max(1, Math.round(value * max));
                root.say(output, asked);
            }
        }
    }
    // Al abrir un sitio con deslizadores se vuelve a preguntar, porque el brillo también se cambia con los botones
    // del propio monitor. Se espera a que termine la animación: el valor anterior ya está en pantalla.
    function refreshSoon(): void { if (outer.length) soon.restart(); }
    Timer { id: soon; interval: 700; onTriggered: root.refresh() }
    Connections { target: Ui; function onOpenChanged(): void { if (Ui.open === "control") root.refreshSoon(); } }
    function refresh(): void {
        if (!talk.running)
            start();
        else
            for (const lamp of outside.instances) say(lamp.output, "?");
    }
    // Lo ya pedido va en la propia orden: el monitor lo recibe sin esperar a la primera lectura.
    function start(): void {
        if (!outer.length || talk.running)
            return;
        const told = outside.instances.map(l => l.asked >= 0 ? `${l.output}=${l.asked}` : l.output);
        talk.told = told.join(" ");
        talk.command = [Config.bin, "ddc", "serve", ...told];
        talk.running = true;
    }
    function say(output: string, what: var): void {
        if (talk.up)
            talk.write(`${output} ${what}\n`);
        else
            start();                        // y si ya estaba arrancando, `onStarted` envía lo que falte
    }
    function hear(line: string): void {
        const news = JSON.parse(line), lamp = outside.instances.find(l => l.output === news.output);
        if (!lamp)
            return;
        lamp.why = news.why ?? "";
        lamp.ready = !news.error;
        if (news.error) {
            lamp.asked = -1;
            return;
        }
        lamp.max = news.max;
        // Al arrastrar puede llegar la respuesta a un valor ya superado: no debe tirar del deslizador.
        if (lamp.asked >= 0 && lamp.asked !== news.asked)
            return;
        lamp.asked = -1;
        lamp.value = news.value / news.max;
    }
    Process {
        id: talk
        property bool up: false
        property bool again: false
        property string told
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root.hear(line) }
        onStarted: {
            up = true;
            for (const lamp of outside.instances)
                if (lamp.asked >= 0 && !talk.told.split(" ").includes(`${lamp.output}=${lamp.asked}`)) write(`${lamp.output} ${lamp.asked}\n`);
        }
        onExited: code => {
            up = false;
            // Si ha fallado, lo pendiente se olvida: relanzarlo repetiría el fallo sin fin.
            if (code !== 0 && !again)
                for (const lamp of outside.instances) lamp.asked = -1;
            // Una orden que llegó justo cuando se cerraba, o un monitor recién conectado.
            if (again || outside.instances.some(l => l.asked >= 0)) { again = false; root.start(); }
        }
    }
    // Un monitor recién encendido tarda un par de segundos en contestar.
    onOuterChanged: settle.restart()
    Timer {
        id: settle
        interval: 2200
        running: true
        onTriggered: if (talk.running) { talk.again = true; talk.signal(15); } else root.start();
    }
}
