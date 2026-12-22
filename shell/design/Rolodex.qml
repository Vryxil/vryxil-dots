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

    Glide { view: root }
    function step(d: int): void { currentIndex = Math.max(0, Math.min(count - 1, currentIndex + d)); }

    delegate: Item {
        id: slot
        required property var modelData
        required property int index
        readonly property bool on: ListView.isCurrentItem
        property real openness: on ? 1 : 0
        Behavior on openness { Move { ms: 460 } }
        width: root.width
        height: root.rowHeight + (root.openHeight - root.rowHeight) * openness

        // Distancia al centro de la ventana de lista: de −1 (arriba) a 1 (abajo).
        readonly property real off: Math.max(-1, Math.min(1, (y + height / 2 - root.contentY - root.height / 2) / (root.height / 2)))
        transform: Rotation {
            origin.x: slot.width / 2
            origin.y: slot.off < 0 ? slot.height : 0
            axis { x: 1; y: 0; z: 0 }
            angle: Motion.full ? -30 * slot.off * Math.abs(slot.off) * (1 - slot.openness) : 0
        }
        opacity: 1 - 0.45 * Math.pow(Math.abs(off), 3)

        Sheet {
            anchors.fill: parent
            anchors.leftMargin: 6 * (1 - slot.openness)
            anchors.rightMargin: 6 * (1 - slot.openness)
            color: Theme.mix(tap.hovered ? Theme.raised : Theme.paper, Theme.raised, slot.openness)
            border: Theme.mix(Theme.line, Theme.accent, slot.openness * 0.6)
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
            readonly property real openness: slot.openness
        }
    }
}
