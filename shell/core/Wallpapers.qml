pragma Singleton

// Biblioteca de fondos y fondo actual.
import QtQuick
import Quickshell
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
    // Pantalla que ya muestra el fondo nuevo (la galería lo despliega hasta llenarla).
    property string settled: ""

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
    function apply(item: var, from: int, screen: string): void {
        error = "";
        direction = from;
        settled = screen;
        current = item;             // respuesta inmediata; el proceso valida y reparte el tema
        setter.exec([Config.bin, "wallpaper", "set", item.path]);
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
