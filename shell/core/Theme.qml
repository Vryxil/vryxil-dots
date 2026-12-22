pragma Singleton

// Paleta activa. Cada color tiene su transición, así que al cambiar de fondo o
// de modo todo el escritorio vira a la vez, sin saltos.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var raw: ({})
    property string mode: "dark"
    property var swatches: []
    property var presets: []
    property bool applying: job.running
    property var report: ({})
    readonly property bool dark: mode === "dark"

    // >>> compartido con el tema de SDDM
    // Valores de arranque: la paleta «Marfil» nocturna, por si aún no hay ninguna guardada.
    property color ground: "#0f0c09"
    property color paper: "#191512"
    property color raised: "#25201c"
    property color sunken: "#120f0c"
    property color line: "#393430"
    property color ink: "#f0ebe7"
    property color ink2: "#c3bcb6"
    property color ink3: "#99918b"
    property color accent: "#e2aca6"
    property color accentInk: "#1c1211"
    property color bloom: "#5e3d3a"
    property color bloomInk: "#fbeae8"
    property color veil: "#372827"
    property color veilInk: "#f3e4e2"
    property color second: "#c3abc6"
    property color secondBloom: "#4c3d4f"
    property color good: "#a3c593"
    property color warn: "#deae7e"
    property color bad: "#fb9892"
    property color badInk: "#1c0f0e"
    property color stage: "#1d1312"
    property color shadow: "#020100"

    component Fade: ColorAnimation { duration: Motion.d(900); easing.type: Easing.InOutCubic }
    Behavior on ground { Fade {} }
    Behavior on paper { Fade {} }
    Behavior on raised { Fade {} }
    Behavior on sunken { Fade {} }
    Behavior on line { Fade {} }
    Behavior on ink { Fade {} }
    Behavior on ink2 { Fade {} }
    Behavior on ink3 { Fade {} }
    Behavior on accent { Fade {} }
    Behavior on accentInk { Fade {} }
    Behavior on bloom { Fade {} }
    Behavior on bloomInk { Fade {} }
    Behavior on veil { Fade {} }
    Behavior on veilInk { Fade {} }
    Behavior on second { Fade {} }
    Behavior on secondBloom { Fade {} }
    Behavior on good { Fade {} }
    Behavior on warn { Fade {} }
    Behavior on bad { Fade {} }
    Behavior on badInk { Fade {} }
    Behavior on stage { Fade {} }
    Behavior on shadow { Fade {} }

    readonly property string serif: "Newsreader"
    readonly property string sans: "Hanken Grotesk"
    readonly property string mono: "DM Mono"

    function alpha(c: color, a: real): color { return Qt.rgba(c.r, c.g, c.b, a); }
    function mix(a: color, b: color, t: real): color {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }
    function use(colors: var): void {
        for (const key in colors) {
            // QML reserva los nombres que empiezan por «on»: onAccent pasa a ser accentInk.
            const name = /^on[A-Z]/.test(key) ? key[2].toLowerCase() + key.slice(3) + "Ink" : key;
            if (!key.startsWith("ansi") && root[name] !== undefined)
                root[name] = colors[key];
        }
    }
    // <<< compartido
    readonly property real grain: (Config.appearance.grain ?? true) ? 1 : 0

    // Vuelve a generar y repartir el tema (Hyprland, Kitty, Dolphin...).
    function refresh(): void {
        if (job.running)
            job.again = true;
        else
            job.running = true;
    }
    function setMode(next: string): void {
        // La paleta contraria ya está calculada: la interfaz cambia al instante.
        if (raw[next])
            use(raw[next]);
        Config.set("appearance", "mode", next);
    }

    Process {
        id: job
        property bool again: false
        command: [Config.bin, "theme", "apply", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.report = JSON.parse(text).report; } catch (e) {}
            }
        }
        onExited: if (again) { again = false; running = true; }
    }
    FileView {
        path: Config.stateDir + "/palette.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const theme = JSON.parse(text());
                root.raw = theme;
                root.mode = theme.mode;
                root.swatches = theme.swatches;
                root.presets = theme.presets ?? [];
                root.use(theme.colors);
            } catch (e) {
                console.warn("palette.json no es válido:", e);
            }
        }
    }
    FileView {
        path: Config.stateDir + "/theme-report.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: try { root.report = JSON.parse(text()); } catch (e) {}
    }
}
