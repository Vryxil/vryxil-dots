// Aplicaciones (SUPER + espacio).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "launcher"
    openMs: 560
    closeMs: 340

    Drawer {
        id: root
        progress: overlay.progress
        placeholder: "Abrir una aplicación"
        empty: query ? "Nada con ese nombre" : "Sin aplicaciones"
        emptyNote: query ? "Prueba con otra palabra: también se busca en la descripción." : ""

        function plain(s: string): string { return (s ?? "").normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }
        // Cuanto menor, mejor: principio del nombre, principio de palabra, dentro del nombre, descripción.
        function rank(app: var, q: string): int {
            const name = plain(app.name);
            if (name.startsWith(q)) return 0;
            if (name.includes(" " + q)) return 1;
            if (name.includes(q)) return 2;
            if (plain(app.genericName).includes(q) || app.keywords.some(k => plain(k).startsWith(q))) return 3;
            return plain(app.comment).includes(q) ? 4 : 9;
        }
        list.model: {
            const q = plain(query.trim()), used = usage.data;
            return DesktopEntries.applications.values
                .filter(a => !a.noDisplay && (!q || rank(a, q) < 9))
                .sort((a, b) => (q ? rank(a, q) - rank(b, q) : 0) || (used[b.id] ?? 0) - (used[a.id] ?? 0) || a.name.localeCompare(b.name));
        }
        onChosen: app => launch(app, null)
        function launch(app: var, action: var): void {
            const next = Object.assign({}, usage.data);
            next[app.id] = (next[app.id] ?? 0) + 1;
            usage.setText(JSON.stringify(next));
            Ui.hide();
            // Quickshell no abre una terminal para los programas de consola.
            if (app.runInTerminal)
                Quickshell.execDetached([Config.bin, "apps", "run", "--", ...(action ?? app).command]);
            else
                (action ?? app).execute();
        }

        FileView {
            id: usage
            property var data: { try { return JSON.parse(text()); } catch (e) { return {}; } }
            path: Config.stateDir + "/launches.json"
            blockLoading: true
            printErrors: false
        }

        list.rowHeight: 50
        list.openHeight: 118
        list.card: Item {
            id: card
            clip: true
            IconImage {
                id: icon
                x: 18
                y: 10 + 14 * openness
                implicitSize: 30 + 18 * openness
                source: Icons.path(entry.icon)
                visible: source.toString() !== ""
            }
            Glyph { anchors.centerIn: icon; visible: !icon.visible; name: "apps"; size: icon.implicitSize * 0.8; color: Theme.ink3 }
            Column {
                x: icon.x + icon.width + 16
                y: 13 + 7 * openness
                width: card.width - x - 20
                spacing: 3
                T { width: parent.width; role: openness > 0.4 ? "serif" : "body"; size: 15 + 7 * openness; text: entry.name; color: on ? Theme.ink : Theme.ink2 }
                T { width: parent.width; role: "caption"; size: 13; opacity: Math.min(1, openness * 3); visible: openness > 0.01; text: entry.comment || entry.genericName || "Aplicación" }
                Row {
                    spacing: 6
                    topPadding: 6
                    opacity: Math.min(1, openness * 3)
                    visible: openness > 0.01
                    Repeater {
                        model: entry.actions.slice(0, 3)
                        Item {
                            id: chip
                            required property var modelData
                            width: label.implicitWidth + 20; height: 24
                            Sheet { anchors.fill: parent; radius: 6; petal: 10; color: hover.hovered ? Theme.bloom : Theme.paper }
                            T { id: label; anchors.centerIn: parent; role: "caption"; text: chip.modelData.name; color: hover.hovered ? Theme.bloomInk : Theme.ink2 }
                            Tap { id: hover; onClicked: root.launch(entry, chip.modelData) }
                        }
                    }
                }
            }
        }
        foot: [
            Kbd { keys: "↑ ↓"; does: "Elegir" },
            Kbd { keys: "↵"; does: "Abrir" },
            Kbd { keys: "Esc"; does: "Cerrar" }
        ]
    }
}
