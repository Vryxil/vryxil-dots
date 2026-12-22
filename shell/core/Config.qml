pragma Singleton

// Preferencias. El archivo lo comparten la interfaz y la orden `plisse`:
// aquí se lee, se vigila y se escribe; Python lo valida al usarlo.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    function _xdg(name: string, fallback: string): string {
        const v = Quickshell.env(name);
        return v && v.startsWith("/") ? v : Quickshell.env("HOME") + fallback;
    }
    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: _xdg("XDG_CONFIG_HOME", "/.config") + "/plisse"
    readonly property string stateDir: _xdg("XDG_STATE_HOME", "/.local/state") + "/plisse"
    readonly property string cacheDir: _xdg("XDG_CACHE_HOME", "/.cache") + "/plisse"
    readonly property string bin: Quickshell.env("PLISSE_BIN") || home + "/.local/bin/plisse"

    property var data: ({})
    readonly property var wallpapers: data.wallpapers ?? ({})
    readonly property var appearance: data.appearance ?? ({})
    readonly property var clipboard: data.clipboard ?? ({})

    readonly property bool clock24: appearance.clock24 ?? true
    readonly property string mode: appearance.mode ?? "dark"
    readonly property string source: appearance.source ?? "wallpaper"

    function set(section: string, key: string, value: var): void {
        const next = JSON.parse(JSON.stringify(data));
        if (!next[section])
            next[section] = {};
        next[section][key] = value;
        data = next;
        file.setText(JSON.stringify(next, null, 2) + "\n");
        if (section === "appearance" && !["clock24", "windowTitle", "grain"].includes(key))
            Theme.refresh();
    }
    function tilde(path: string): string {
        return path.startsWith(home + "/") ? "~" + path.slice(home.length) : path;
    }

    FileView {
        id: file
        path: root.configDir + "/settings.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.data = JSON.parse(text());
            } catch (e) {
                console.warn("settings.json no es válido:", e);
            }
        }
    }
}
