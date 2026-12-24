// Lo elegido, de cerca. Cada cosa nueva se despliega como la hoja siguiente del archivador.
import QtQuick
import qs.core
import qs.design

Item {
    id: root
    property real arrive: 1
    readonly property var many: Object.values(Chooser.marks)
    readonly property var row: many.length > 1 ? null : many[0] ?? Chooser.picked
    readonly property string file: row && Chooser.about ? Chooser.about.file : ""
    property real turn: 1
    // Al pasar deprisa con las flechas no se pliega nada: solo cuando se sabe qué enseñar.
    readonly property string shows: many.length > 1 ? "·" + many.length : Chooser.about?.path ?? ""
    // Y si la carpeta cambia sola (una descarga en marcha), lo que ya se enseñaba no se vuelve a desplegar.
    property string last
    onShowsChanged: {
        if (!shows || shows === last) return;
        last = shows;
        if (Motion.full) flip.restart();
    }
    onRowChanged: if (!row && many.length < 2) last = ""
    Move { id: flip; target: root; property: "turn"; from: 0.12; to: 1; ms: 480; curve: Motion.steady }

    Pleat {
        anchors.fill: parent
        progress: Math.min(root.arrive, root.turn)
        vertical: false
        folds: 4
        hinge: 0
        stagger: 0.5
        bleed: 6
        Sheet { anchors.fill: parent; radius: 12; petal: 44; color: Theme.sunken; borderOpacity: 0.55 }
        Column {
            x: 16; y: 16; width: parent.width - 32
            spacing: 14
            Item {
                width: parent.width
                readonly property real room: Math.min(root.height - 168, width * 1.1)
                height: art.visible && art.ready ? art.height : Math.min(room, 156)
                Masked {
                    id: art
                    anchors.centerIn: parent
                    readonly property real k: Math.min(parent.width / ratio, parent.room)
                    width: k * ratio; height: k
                    visible: root.file !== ""
                    source: Chooser.address(root.file)
                    decode: 512
                    radii: Qt.vector4d(9, 9, 30, 9)
                }
                // Varias cosas, un abanico; una sola sin imagen, su dibujo.
                Repeater {
                    model: root.many.length > 1 ? Math.min(5, root.many.length) : 0
                    Sheet {
                        required property int index
                        readonly property int n: Math.min(5, root.many.length)
                        width: 78; height: 104
                        x: (parent.width - width) / 2; y: (parent.height - height) / 2 + 10
                        radius: 8; petal: 22
                        color: Theme.mix(Theme.raised, Theme.bloom, (index + 1) / n)
                        border: Theme.accent; borderOpacity: 0.4
                        transformOrigin: Item.Bottom
                        rotation: (index - (n - 1) / 2) * 15 * root.turn
                        id: card
                        readonly property var row: root.many[root.many.length - n + index] ?? null
                        readonly property string picture: row ? Chooser.thumbs[Chooser.path(row)] ?? "" : ""
                        Glyph { visible: card.index === card.n - 1 && !card.picture; anchors.centerIn: parent; name: card.row?.k ?? "page"; size: 30; color: Theme.bloomInk }
                        Masked { anchors { fill: parent; margins: 4 } visible: card.picture !== ""; source: Chooser.address(card.picture); decode: 256; radii: Qt.vector4d(5, 5, 18, 5) }
                    }
                }
                Sheet {
                    anchors.centerIn: parent
                    visible: root.many.length < 2 && !(root.file && art.ready)
                    width: 112; height: 132
                    radii: Qt.vector4d(root.row ? 12 : 56, root.row ? 12 : 56, root.row ? 36 : 8, root.row ? 12 : 8)
                    color: Theme.raised; borderOpacity: 0.6
                    Glyph { anchors.centerIn: parent; name: root.row?.k ?? (Chooser.dirs ? "folder" : "page"); size: 44; stroke: 1.1; color: root.row ? Theme.accent : Theme.ink3 }
                }
            }
            Column {
                width: parent.width
                spacing: 4
                T {
                    width: parent.width; role: "serif"; size: 18; wrapMode: Text.Wrap; maximumLineCount: 3
                    font.italic: !root.row && root.many.length < 2
                    text: root.many.length > 1 ? `${root.many.length} elegidos` : root.row ? root.row.n : Chooser.dirs ? "Esta carpeta" : "Nada elegido"
                }
                T {
                    width: parent.width; role: "caption"; size: 13; color: Theme.ink2; wrapMode: Text.Wrap; maximumLineCount: 2; visible: text !== ""
                    text: root.many.length > 1 ? Chooser.bytes(root.many.reduce((sum, r) => sum + Math.max(0, r.s), 0)) : root.row ? [Chooser.about?.what, Chooser.about?.detail].filter(t => t).join(", ") : ""
                }
                T {
                    width: parent.width; role: "caption"; visible: root.row !== null && root.many.length < 2
                    text: root.row ? [root.row.s < 0 ? "" : Chooser.bytes(root.row.s), Chooser.when(root.row.t, true)].filter(t => t).join(" · ") : ""
                }
            }
        }
    }
}
