pragma Singleton

// Biblioteca de fondos y fondo actual.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property var items: []
    property var rejected: []
    property var directories: []
    property var current: ({})
    property var favorites: []
    readonly property bool scanning: scan.running
    property string error: ""
    // De dónde nace la transición: -1 izquierda, 0 centro, 1 derecha.
    property int direction: 0
    // Pantalla en la que el cambio lo hace la galería, desplegando la hoja elegida. Allí el fondo tiene el nuevo preparado
    // detrás, pero no lo enseña hasta que la hoja cubre la pantalla.
    property string settled: ""
    property bool covered: false

    // Cómo se cambia y cómo se encuadra. Lo comparten el fondo y la galería, para que al pasar de una a otro no se mueva nada.
    readonly property string style: Motion.none ? "none" : !Motion.full ? "veil" : (Config.wallpapers.transition ?? "pleat")
    readonly property bool cover: (Config.wallpapers.fit ?? "cover") === "cover"
    readonly property bool parallax: Motion.full && (Config.wallpapers.parallax ?? true) && cover
    readonly property real over: parallax ? 1.03 : 1
    // El fondo se desliza un poco según el escritorio en que estés: de -0,5 a 0,5.
    function drift(screen: var): real {
        return parallax ? (Math.max(1, Math.min(10, Hyprland.monitorFor(screen)?.activeWorkspace?.id ?? 1)) - 1) / 9 - 0.5 : 0;
    }

    readonly property var collections: {
        const out = [{ id: "all", name: "Todos", items: items }];
        const fav = items.filter(i => favorites.includes(i.path));
        if (fav.length)
            out.push({ id: "fav", name: "Favoritos", items: fav });
        const names = [...new Set(items.map(i => i.collection).filter(c => c))].sort((a, b) => a.localeCompare(b));
        if (names.length > 1 || (names.length === 1 && items.some(i => !i.collection)))
            for (const name of names)
                out.push({ id: name, name: name, items: items.filter(i => i.collection === name) });
        // Con todo en una sola carpeta, la segunda sección ordena por luz.
        if (out.length === 1 && items.length > 2) {
            out.push({ id: "light", name: "Claros", items: items.filter(i => i.seed.light >= 0.55) });
            out.push({ id: "dark", name: "Oscuros", items: items.filter(i => i.seed.light < 0.55) });
        }
        return out.filter(c => c.items.length || c.id === "all");
    }

    function rescan(): void {
        error = "";
        if (!scan.running)
            scan.running = true;
    }
    function apply(item: var, from: int, screen: string, later: bool): void {
        error = "";
        direction = from;
        covered = false;
        settled = screen;
        current = item;             // respuesta inmediata; el proceso valida y reparte el tema
        chosen = item.path;
        if (!later)
            commit();
    }
    // Guarda la elección y reparte los colores. La galería lo pide a mitad del gesto: así no le quita sitio al empezar, y los
    // colores nuevos llegan cuando el escritorio vuelve a verse.
    property string chosen: ""
    function commit(): void {
        if (chosen)
            setter.exec([Config.bin, "wallpaper", "set", chosen]);
        chosen = "";
    }
    function toggleFavorite(path: string): void {
        favorites = favorites.includes(path) ? favorites.filter(p => p !== path) : [...favorites, path];
        favFile.setText(JSON.stringify(favorites));
    }

    Process {
        id: scan
        command: [Config.bin, "library", "--json"]
        stdout: StdioCollector {}
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim().replace(/^plisse: /, "") }
    }
    Process {
        id: setter
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim().replace(/^plisse: /, "") }
        onExited: code => { if (code !== 0) currentFile.reload(); }
    }
    FileView {
        path: Config.cacheDir + "/library.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const index = JSON.parse(text());
                root.items = index.items;
                root.rejected = index.rejected;
                root.directories = index.directories;
            } catch (e) { console.warn("library.json no es válido:", e); }
        }
    }
    FileView {
        id: currentFile
        path: Config.stateDir + "/wallpaper.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const next = JSON.parse(text());
                if (next.render !== root.current.render)
                    root.current = next;
            } catch (e) { console.warn("wallpaper.json no es válido:", e); }
        }
    }
    FileView {
        id: favFile
        path: Config.stateDir + "/favorites.json"
        printErrors: false
        onLoaded: try { root.favorites = JSON.parse(text()); } catch (e) {}
    }
}
