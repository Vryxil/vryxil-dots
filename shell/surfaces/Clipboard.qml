// Portapapeles (SUPER + V).
import QtQuick
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "clipboard"
    openMs: 560
    closeMs: 220
    onOpenChanged: if (open) Clip.refresh()
    onAliveChanged: if (!alive) Clip.details = {}      // lo que se miró no se queda en memoria

    Drawer {
        id: root
        progress: overlay.progress
        property string kind: "all"
        property bool confirming: false
        readonly property var icons: ({ image: "image", link: "link", code: "code", color: "color", path: "path", text: "text" })
        readonly property var kinds: [
            { value: "all", label: "Todo" }, { value: "text", label: "Texto" }, { value: "image", label: "Imágenes" },
            { value: "link", label: "Enlaces" }, { value: "color", label: "Colores" }
        ]
        placeholder: "Buscar en lo copiado"
        empty: Clip.error ? "No se pudo leer el historial" : query || kind !== "all" ? "Sin coincidencias" : Clip.paused ? "Modo privado" : "Nada por aquí"
        emptyNote: Clip.error || (query || kind !== "all" ? "" : Clip.paused ? "Mientras esté activo, no se guarda nada de lo que copies." : "Lo que copies aparecerá aquí. Las contraseñas de tu gestor no se guardan.")

        function plain(s: string): string { return s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }
        list.model: {
            const q = plain(query.trim());
            return Clip.entries.filter(e => (kind === "all" || e.kind === kind || (kind === "text" && (e.kind === "code" || e.kind === "path"))) && (!q || plain(e.text).includes(q)));
        }
        list.onPickedChanged: { confirming = false; if (list.picked) Clip.look(list.picked.id); }
        Connections { target: Clip; function onEntriesChanged(): void { if (root.list.picked) Clip.look(root.list.picked.id); } }

        onChosen: e => {
            // Se cierra antes de pegar para que el foco vuelva a la ventana de destino.
            Ui.hide();
            Clip.use(e.id, Config.clipboard.autoPaste ?? true);
        }
        onKey: e => {
            if (e.key === Qt.Key_Delete && (e.modifiers & Qt.ShiftModifier)) wipe();
            else if (e.key === Qt.Key_Delete && list.picked) { const i = list.currentIndex; Clip.remove(list.picked.id); list.currentIndex = Math.min(i, list.count - 1); }
            else if (e.key === Qt.Key_P && (e.modifiers & Qt.ControlModifier)) Clip.pause(!Clip.paused);
            else if (e.key === Qt.Key_C && (e.modifiers & Qt.ControlModifier) && list.picked) { Clip.use(list.picked.id, false); Ui.hide(); }
            else if (e.key === Qt.Key_Right && !query) turn(1);
            else if (e.key === Qt.Key_Left && !query) turn(-1);
            else return;
            e.accepted = true;
        }
        function turn(d: int): void {
            const i = kinds.findIndex(k => k.value === kind);
            kind = kinds[Math.max(0, Math.min(kinds.length - 1, i + d))].value;
        }
        function wipe(): void {
            if (!confirming) { confirming = true; return; }
            confirming = false;
            Clip.wipe();
        }

        tools: [
            Button { kind: "quiet"; icon: Clip.paused ? "private" : "eye"; current: Clip.paused; focusable: false; onClicked: Clip.pause(!Clip.paused) },
            Button {
                kind: root.confirming ? "danger" : "quiet"
                icon: "trash"
                text: root.confirming ? "Borrar todo" : ""
                enabled: Clip.entries.length > 0
                focusable: false
                onClicked: root.wipe()
            },
            Button { kind: "quiet"; icon: "sliders"; focusable: false; onClicked: Ui.settings("clipboard") }
        ]
        aside: Choice { options: root.kinds; value: root.kind; activeFocusOnTab: false; onPicked: v => { root.kind = v; root.list.currentIndex = 0; } }

        list.rowHeight: 44
        list.openHeight: 168
        list.card: Item {
            id: card
            clip: true
            readonly property var full: on ? Clip.details[entry.id] ?? null : null
            Glyph { x: 16; y: 13; size: 18; name: root.icons[entry.kind]; color: on ? Theme.accent : Theme.ink3 }
            // Plegada: una línea.
            T {
                x: 48; y: 13
                width: card.width - x - 18
                opacity: 1 - openness * 1.6
                visible: opacity > 0
                text: entry.kind === "image" ? `Imagen ${entry.format}, ${entry.text}` : entry.text
                color: Theme.ink2
                maximumLineCount: 1
            }
            // Desplegada: el contenido.
            Item {
                anchors { fill: parent; leftMargin: 48; topMargin: 14; rightMargin: 20; bottomMargin: 12 }
                opacity: Math.max(0, openness * 1.6 - 0.6)
                visible: opacity > 0
                Masked {
                    visible: entry.kind === "image"
                    width: Math.min(parent.width - 150, height * (entry.width ?? 1) / Math.max(1, entry.height ?? 1))
                    height: parent.height
                    decode: 720
                    source: card.full?.image ? "file://" + card.full.image : ""
                }
                Column {
                    visible: entry.kind === "image"
                    anchors { right: parent.right; bottom: parent.bottom }
                    T { anchors.right: parent.right; role: "serif"; size: 20; text: entry.text }
                    T { anchors.right: parent.right; role: "caption"; text: `${entry.format ?? ""}   ${entry.size ?? ""}` }
                }
                Sheet {
                    visible: entry.kind === "color"
                    width: 104; height: parent.height
                    radius: 8; petal: 30
                    color: entry.kind === "color" ? entry.text.trim() : "transparent"
                }
                T {
                    x: entry.kind === "color" ? 128 : 0
                    visible: entry.kind !== "image"
                    width: parent.width - x
                    height: parent.height - 20
                    role: entry.kind === "code" || entry.kind === "path" ? "mono" : entry.kind === "color" ? "title" : "body"
                    size: role === "mono" ? 13 : role === "title" ? 28 : 14
                    color: Theme.ink
                    wrapMode: role === "mono" ? Text.WrapAnywhere : Text.Wrap
                    text: (card.full?.text ?? entry.text).trim()
                    clip: true
                    maximumLineCount: 6
                }
                T {
                    anchors { left: parent.left; bottom: parent.bottom; leftMargin: entry.kind === "color" ? 128 : 0 }
                    visible: entry.kind !== "image" && card.full !== null && card.full.length > 0
                    role: "caption"
                    text: card.full ? (card.full.lines > 1 ? `${card.full.lines} líneas, ` : "") + `${card.full.length} caracteres` : ""
                }
            }
        }
        foot: [
            Kbd { keys: "↵"; does: (Config.clipboard.autoPaste ?? true) ? "Pegar" : "Copiar" },
            Kbd { keys: "← →"; does: "Tipo" },
            Kbd { keys: "Supr"; does: "Olvidar" },
            Kbd { keys: "Ctrl P"; does: "Modo privado" },
            Kbd { keys: "Esc"; does: "Cerrar" }
        ]
    }
}
