// Fichero giratorio: una lista en la que la ficha elegida se despliega y las
// demás se inclinan alejándose, como tarjetas en su eje.
import QtQuick
import qs.core

ListView {
    id: root
    property real rowHeight: 48
    property real openHeight: 150
    property Component card             // recibe `entry`, `on` (elegida) y `openness` (0..1)
    property string keyRole: "id"
    signal chosen(var entry)
    readonly property var picked: currentIndex >= 0 && currentIndex < count ? model[currentIndex] : null

    clip: true
    spacing: 4
    boundsBehavior: Flickable.StopAtBounds
    highlightFollowsCurrentItem: true
    highlightRangeMode: ListView.ApplyRange
    preferredHighlightBegin: height * 0.22
    preferredHighlightEnd: height * 0.62
    highlightMoveDuration: Motion.d(420)
    highlightMoveVelocity: -1
    highlightResizeDuration: 0
    cacheBuffer: 400
    reuseItems: false
    currentIndex: 0

    // Entre todas las fichas despliegan un solo papel: lo que gana la elegida lo pierden las que se cierran, y las de más
    // abajo no se mueven de su sitio aunque se pase deprisa.
    readonly property real unrolled: { let sum = 0; for (const slot of contentItem.children) sum += slot.share ?? 0; return sum; }

    Glide { view: root }
    function step(d: int): void { currentIndex = Math.max(0, Math.min(count - 1, currentIndex + d)); }

    delegate: Item {
        id: slot
        required property var modelData
        required property int index
        readonly property bool on: ListView.isCurrentItem
        property real openness: on ? 1 : 0
        Crease on openness { ms: 400 }
        // El color contesta enseguida; el papel se toma lo suyo.
        property real glow: on ? 1 : 0
        Behavior on glow { Move { ms: 240 } }
        readonly property real tail: root.openHeight - root.rowHeight
        readonly property real share: openness > 0.001 ? paper.reachAt(openness) : 0
        readonly property real part: share > 0 ? share / Math.max(root.unrolled, share) : 0
        width: root.width
        height: root.rowHeight + tail * paper.reach

        // Distancia al centro de la ventana de lista: de −1 (arriba) a 1 (abajo).
        readonly property real off: Math.max(-1, Math.min(1, (y + height / 2 - root.contentY - root.height / 2) / (root.height / 2)))
        transform: Rotation {
            origin.x: slot.width / 2
            origin.y: slot.off < 0 ? slot.height : 0
            axis { x: 1; y: 0; z: 0 }
            angle: Motion.full ? -30 * slot.off * Math.abs(slot.off) * (1 - slot.openness) : 0
        }
        opacity: 1 - 0.45 * Math.pow(Math.abs(off), 3)

        // La ficha es un solo papel, con lo escrito encima: la línea de arriba queda plana y el resto se pliega contra ella.
        Pleat {
            id: paper
            width: parent.width
            height: root.rowHeight + (slot.openness > 0.001 ? slot.tail : 0)
            head: root.rowHeight
            progress: fit(slot.part)
            folds: Math.max(2, Math.round(slot.tail / 42))

            Sheet {
                x: 6 * (1 - slot.openness)
                width: parent.width - 2 * x
                height: root.rowHeight + (parent.height - root.rowHeight) * Math.min(1, slot.openness * 5)
                color: Theme.mix(tap.hovered ? Theme.raised : Theme.paper, Theme.raised, slot.glow)
                border: Theme.mix(Theme.line, Theme.accent, slot.glow * 0.6)
                borderOpacity: tap.hovered || slot.on ? 0.9 : 0.45
                radius: 9
                petal: 9 + 21 * slot.openness
            }
            Tap {
                id: tap
                onClicked: slot.on ? root.chosen(slot.modelData) : root.currentIndex = slot.index
                onDoubleClicked: root.chosen(slot.modelData)
            }
            Loader {
                anchors.fill: parent
                sourceComponent: root.card
                readonly property var entry: slot.modelData
                readonly property bool on: slot.on
                readonly property real openness: paper.reach       // lo escrito va con el papel
            }
        }
    }
}
