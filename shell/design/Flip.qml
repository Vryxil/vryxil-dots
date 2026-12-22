// Texto que cambia como una lámina de calendario: la vieja se pliega hacia arriba y la nueva se despliega.
import QtQuick
import qs.core

Item {
    id: root
    property string text
    property string role: "display"
    property real size: 56
    property color color: Theme.ink
    property bool italic: false
    property int delay: 0
    property real maxWidth: 100000
    property int weight: 230
    property string shown
    property string leaving
    property real turn: 1
    implicitWidth: now.width
    implicitHeight: now.implicitHeight

    onTextChanged: {
        if (!shown || Motion.none) { shown = text; return; }
        if (text === shown) return;
        leaving = shown;
        shown = text;
        anim.restart();
    }
    Component.onCompleted: shown = text

    SequentialAnimation {
        id: anim
        PropertyAction { target: root; property: "turn"; value: 0 }
        PauseAnimation { duration: Motion.d(root.delay) }
        Move { target: root; property: "turn"; from: 0; to: 1; ms: 560 }
        PropertyAction { target: root; property: "leaving"; value: "" }
    }
    T {
        visible: root.turn < 0.6
        role: root.role; size: root.size; weight: root.weight
        text: root.leaving
        color: root.color
        font.italic: root.italic
        width: Math.min(implicitWidth, root.maxWidth)
        opacity: 1 - Math.min(1, root.turn * 2.2)
        transform: Rotation { origin.y: 0; axis { x: 1; y: 0; z: 0 } angle: 88 * Math.min(1, root.turn * 1.8) }
    }
    T {
        id: now
        role: root.role; size: root.size; weight: root.weight
        text: root.shown
        color: root.color
        font.italic: root.italic
        width: Math.min(implicitWidth, root.maxWidth)
        opacity: Math.min(1, root.turn * 1.6)
        transform: Rotation { origin.y: now.height; axis { x: 1; y: 0; z: 0 } angle: -80 * (1 - root.turn) }
    }
}
