pragma Singleton

// Temas de iconos. El catálogo se pide al abrir Ajustes; los iconos de las aplicaciones
// (lanzador y avisos) se vuelven a cargar cuando se cambia de tema.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var items: ({})            // id → { name, variant, adapts, samples }
    property var order: []
    property string fallback: "Plisse"
    property string missing: ""
    readonly property bool loading: job.running
    readonly property string own: "Plisse"
    readonly property string chosen: Config.appearance.icons ?? own
    readonly property string current: items[chosen] ? chosen : fallback

    property bool watching: false       // el selector está a la vista

    function scan(): void {
        if (job.running)
            job.again = true;
        else
            job.running = true;
    }
    function pick(id: string): void { if (id !== chosen) Config.set("appearance", "icons", id); }

    // Quien muestre estos iconos debe cargarlos sin `asynchronous`: el cargador de KDE no admite varios
    // hilos y, si coincide con un cambio de tema, cierra toda la interfaz.
    // Qt recuerda cada imagen por su dirección: `stamp` la hace distinta con cada tema.
    property int stamp: 0
    function path(name: string): string {
        const p = Quickshell.iconPath(name, true);
        return p.startsWith("image://icon/") && !p.includes("?") ? `${p}?fallback=plisse-${stamp}` : p;
    }
    // El icono de una aplicación, por cualquiera de los nombres con que se presenta.
    function app(names: var): string {
        for (const n of names.filter(n => n)) {
            const found = (DesktopEntries.byId(n) ?? DesktopEntries.heuristicLookup(n))?.icon || n;
            const p = path(found) || path(found.toLowerCase());
            if (p) return p;
        }
        return "";
    }
    readonly property string face: [chosen, Config.appearance.pleatedFolders ?? false, Theme.mode].join()
    onFaceChanged: stale = true
    property bool stale: false
    Connections {
        target: Theme
        // El informe llega cuando KDE ya ha recibido el aviso, venga el cambio de aquí o de la terminal.
        function onReportChanged(): void {
            if (root.stale) { root.stale = false; root.stamp++; }
            if (root.watching) root.scan();
        }
        function onRawChanged(): void { if (root.watching) root.scan(); }     // las muestras se tiñen con la paleta
    }

    Process {
        id: job
        property bool again: false
        onExited: if (again) { again = false; running = true; }
        command: [Config.bin, "icons", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const book = JSON.parse(text), next = {};
                    for (const item of book.items) next[item.id] = item;
                    root.fallback = book.current;
                    root.missing = book.missing;
                    root.items = next;
                    // El elegido va detrás del de la casa; el orden no cambia al elegir otro, para que nada salte.
                    const known = root.order.filter(id => next[id]);
                    const fresh = Object.keys(next).filter(id => !known.includes(id));
                    root.order = known.length ? [...known, ...fresh] : [...new Set([root.own, book.current, ...fresh])].filter(id => next[id]);
                } catch (e) {
                    console.warn("No se han podido leer los temas de iconos:", e);
                }
            }
        }
    }
}
