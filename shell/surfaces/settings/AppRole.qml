// Un oficio (navegador, imágenes…) y quien lo hace. Plegado enseña la elegida; desplegado, todas las candidatas.
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.core
import qs.design

Item {
    id: root
    property var info: ({})
    property bool open: false
    signal toggled()
    signal picked(string app)
    signal settled()                    // ha terminado de desplegarse
    readonly property var face: ({
        browser: { icon: "globe", note: "Enlaces y páginas web" },
        mail: { icon: "mail", note: "Direcciones de correo" },
        files: { icon: "folder", note: "Carpetas y Super + E" },
        terminal: { icon: "terminal", note: "Super + Intro y programas de consola" },
        text: { icon: "text", note: "Notas, código y configuración" },
        images: { icon: "image", note: "Fotos, dibujos y capturas" },
        video: { icon: "film", note: "Películas y grabaciones" },
        music: { icon: "music", note: "Canciones y audio" },
        pdf: { icon: "page", note: "Documentos PDF" },
        archives: { icon: "box", note: "ZIP, 7Z, TAR y parecidos" }
    }[info.id] ?? { icon: "apps", note: "" })
    readonly property var items: info.items ?? []
    readonly property var chosen: items.find(i => i.id === info.current) ?? null
    readonly property bool empty: items.length === 0
    readonly property bool hot: tap.hovered || head.activeFocus
    readonly property string remark: {
        if (empty) return `No hay ninguna instalada. Por ejemplo: sudo pacman -S ${info.hint}`;
        if (info.pinned) return `Tu user.lua fija «${info.pinned}» para el atajo, y manda sobre esto.`;
        if (info.missing) return "La que tenías ya no está instalada. Elige otra.";
        if (!chosen) return info.id === "files" ? "Super + E abre Dolphin. En lo demás, cada programa decide." : face.note + ". Cada programa decide por su cuenta.";
        const apart = info.apart ?? [];
        if (apart.length) return apart.map(a => `${a.types.length > 1 ? a.types.slice(0, -1).join(", ") + " y " + a.types[a.types.length - 1] : a.types[0]}: ${a.app}`).join(" · ");
        if (info.id === "terminal" && chosen.id !== "kitty.desktop") return face.note + ". Los colores de Plissé solo visten a Kitty.";
        return face.note;
    }
    readonly property real closed: 60
    property real openness: open ? 1 : 0
    Behavior on openness { Move { ms: 520 } }
    onOpennessChanged: if (openness === 1 && open) settled()

    // El foco no se queda en una ficha que ya no se ve.
    function choose(app: string): void { head.forceActiveFocus(); picked(app); }
    Keys.onEscapePressed: e => { e.accepted = open; if (open) { head.forceActiveFocus(); toggled(); } }

    Layout.fillWidth: true
    implicitHeight: closed + (deck.height + 18) * openness

    Sheet {
        anchors.fill: parent
        radius: 11
        petal: 16 + 22 * root.openness + (root.hot && !root.open ? 8 : 0)
        color: Theme.mix(root.hot && !root.empty ? Theme.mix(Theme.paper, Theme.raised, 0.6) : Theme.paper, Theme.raised, root.openness)
        border: Theme.mix(Theme.line, Theme.accent, root.openness * 0.5)
        borderOpacity: 0.7
        Behavior on color { enabled: root.openness === 0; Tint {} }
    }
    Item {
        id: head
        width: parent.width; height: root.closed
        activeFocusOnTab: !root.empty
        Keys.onReturnPressed: root.toggled()
        Keys.onSpacePressed: root.toggled()
        Ring { on: head.activeFocus; petal: 24 }
        Glyph { x: 18; anchors.verticalCenter: parent.verticalCenter; name: root.face.icon; size: 20; color: root.open ? Theme.accent : root.empty ? Theme.ink3 : Theme.ink2 }
        Column {
            anchors { left: parent.left; leftMargin: 54; right: who.left; rightMargin: 20; verticalCenter: parent.verticalCenter }
            spacing: 2
            T { role: "label"; size: 14; width: parent.width; text: root.info.name ?? ""; color: root.empty ? Theme.ink2 : Theme.ink }
            T { role: "caption"; width: parent.width; text: root.remark; color: root.info.missing && !root.empty ? Theme.warn : Theme.ink3 }
        }
        Row {
            id: who
            anchors { right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
            spacing: 11
            IconImage {
                id: mark
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 26
                visible: root.chosen !== null && source.toString() !== ""
                source: root.chosen?.icon ? Icons.path(root.chosen.icon) : ""
            }
            T {
                anchors.verticalCenter: parent.verticalCenter
                role: "serif"; size: 18
                font.italic: root.open || !root.chosen
                width: Math.min(implicitWidth, 210)
                text: root.empty ? "Ninguna" : root.chosen?.name ?? "Sin elegir"
                color: root.chosen ? Theme.ink : Theme.ink3
            }
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                opacity: root.empty ? 0 : 1
                name: "down"; size: 14; color: Theme.ink3
                rotation: 180 * root.openness
            }
        }
        Tap { id: tap; enabled: !root.empty; onClicked: root.toggled() }
    }
    Pleat {
        id: deck
        x: 18; y: root.closed
        width: parent.width - 36
        height: tiles.implicitHeight
        visible: root.openness > 0.001
        progress: root.openness
        folds: Math.max(2, Math.round(height / 34))
        Flow {
            id: tiles
            width: parent.width
            spacing: 8
            Repeater {
                model: root.items
                Item {
                    id: tile
                    required property var modelData
                    readonly property bool on: modelData.id === root.info.current
                    readonly property bool hot: hover.hovered || activeFocus
                    width: (tiles.width - 16) / 3; height: 54
                    activeFocusOnTab: root.open
                    Keys.onReturnPressed: root.choose(modelData.id)
                    Keys.onSpacePressed: root.choose(modelData.id)
                    Sheet {
                        anchors.fill: parent
                        radius: 9
                        petal: tile.on ? 27 : tile.hot ? 22 : 14
                        color: tile.on ? Theme.bloom : tile.hot ? Theme.mix(Theme.paper, Theme.veil, 0.7) : Theme.paper
                        border: tile.on ? Theme.accent : Theme.line
                        borderOpacity: 0.9
                        Behavior on petal { Move { ms: 360; curve: Motion.swing } }
                        Behavior on color { Tint {} }
                    }
                    IconImage {
                        id: icon
                        x: 13; anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 28
                        source: tile.modelData.icon ? Icons.path(tile.modelData.icon) : ""
                        visible: source.toString() !== ""
                        scale: tile.hot ? 1.08 : 1
                        Behavior on scale { Move { ms: 320; curve: Motion.swing } }
                    }
                    Glyph { anchors.centerIn: icon; visible: !icon.visible; name: "apps"; size: 22; color: Theme.ink3 }
                    T {
                        x: 53; width: parent.width - x - 18
                        anchors.verticalCenter: parent.verticalCenter
                        role: "label"
                        text: tile.modelData.name
                        color: tile.on ? Theme.bloomInk : tile.hot ? Theme.ink : Theme.ink2
                    }
                    Ring { on: tile.activeFocus; petal: 24 }
                    Tap { id: hover; onClicked: root.picked(tile.modelData.id) }
                }
            }
        }
    }
}
