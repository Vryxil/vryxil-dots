// Equilibrio entre izquierda y derecha. Los pliegues se abren desde el centro hacia el lado que manda;
// a cada extremo, un altavoz en arco lleno hasta lo que suena. Pulsar un altavoz lo pone a prueba.
import QtQuick
import qs.core

Item {
    id: root
    property real value: 0              // -1 izquierda … 1 derecha
    property real level: 1              // volumen general
    property string testing: ""         // left | right
    signal moved(real value)
    signal tested(string side)
    implicitWidth: 480
    implicitHeight: 86

    component Voice: Item {
        id: voice
        property string side
        property string letter
        property real share             // cuánto del volumen le toca
        readonly property bool busy: root.testing === side
        width: 58; height: 72
        anchors.verticalCenter: parent.verticalCenter
        activeFocusOnTab: true
        Keys.onReturnPressed: root.tested(side)
        Keys.onSpacePressed: root.tested(side)
        scale: tap.pressed ? 0.95 : 1
        Behavior on scale { Move { ms: 320; curve: Motion.swing } }
        readonly property vector4d arch: Qt.vector4d(29, 29, 6, 6)
        // Al sonar, dos ondas de papel se abren una sola vez.
        property real wave: 0
        onBusyChanged: if (busy) ripple.restart()
        Move on wave { id: ripple; running: false; from: 0; to: 1; ms: 1100 }
        Repeater {
            model: 2
            Sheet {
                required property int index
                readonly property real w: Math.max(0, Math.min(1, voice.wave * 1.4 - index * 0.3))
                anchors.centerIn: parent
                visible: w > 0 && w < 1
                width: voice.width + 30 * w; height: voice.height + 30 * w
                radii: Qt.vector4d(width / 2, width / 2, 6 + 8 * w, 6 + 8 * w)
                color: "transparent"; border: Theme.accent; borderOpacity: (1 - w) * 0.8
            }
        }
        Sheet { anchors.fill: parent; radii: voice.arch; color: tap.hovered ? Theme.raised : Theme.paper; border: voice.activeFocus || voice.busy ? Theme.accent : Theme.line; borderOpacity: 1 }
        Item {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: parent.height * voice.fill
            clip: true
            property alias fill: voice.fill
            Sheet { width: voice.width; height: voice.height; anchors.bottom: parent.bottom; radii: voice.arch; color: Theme.bloom; borderOpacity: 0 }
        }
        property real fill: root.level * share
        Behavior on fill { Move { ms: 260 } }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 14; role: "serif"; size: 21; font.italic: voice.busy; text: voice.letter; color: voice.fill > 0.72 ? Theme.bloomInk : Theme.ink2 }
        Glyph { anchors.horizontalCenter: parent.horizontalCenter; y: 44; size: 15; name: "volume"; color: voice.busy ? Theme.accent : voice.fill > 0.3 ? Theme.bloomInk : Theme.ink3; opacity: tap.hovered || voice.busy || voice.activeFocus ? 1 : 0.55 }
        Tap { id: tap; onClicked: root.tested(voice.side) }
    }
    Voice { id: left; side: "left"; letter: "I"; share: Math.min(1, 1 - root.value) }

    Item {
        id: rail
        anchors { left: left.right; right: right.left; leftMargin: 22; rightMargin: 22; verticalCenter: parent.verticalCenter }
        height: 30
        activeFocusOnTab: true
        Keys.onLeftPressed: root.moved(root.value - 0.05)
        Keys.onRightPressed: root.moved(root.value + 0.05)
        Keys.onPressed: e => { if (e.key === Qt.Key_Home) { root.moved(0); e.accepted = true; } }
        readonly property int count: 41
        property real shown: root.value
        Behavior on shown { enabled: !area.pressed; Move { ms: 320 } }
        Row {
            anchors.fill: parent
            Repeater {
                model: rail.count
                Item {
                    id: leaf
                    required property int index
                    readonly property real at: (index - 20) / 20            // -1 … 1
                    readonly property bool mid: index === 20
                    readonly property real on: mid ? 1 : at * rail.shown > 0 ? Math.max(0, Math.min(1, (Math.abs(rail.shown) - Math.abs(at)) * 20 + 1)) : 0
                    readonly property real near: Math.max(0, 1 - Math.abs(rail.shown - at) * 20 / 2.2)
                    width: rail.width / rail.count; height: rail.height
                    Rectangle {
                        anchors.centerIn: parent
                        width: 2 + (leaf.width - 4.5) * leaf.on
                        height: rail.height * (0.36 + 0.2 * leaf.on + (area.containsMouse || rail.activeFocus ? 0.44 : 0.28) * leaf.near)
                        radius: Math.min(width, 3)
                        color: leaf.on > 0.02 ? (leaf.index % 2 ? Theme.accent : Theme.mix(Theme.accent, Theme.paper, 0.22)) : Theme.line
                        Behavior on height { Move { ms: 200 } }
                    }
                }
            }
        }
        Tap {
            id: area
            function at(x: real): void { root.moved(Math.max(-1, Math.min(1, (x / width) * 2 - 1))); }
            onPressed: e => { rail.forceActiveFocus(); at(e.x); }
            onPositionChanged: e => { if (pressed) at(e.x); }
            onDoubleClicked: root.moved(0)
            readonly property Steps wheel: Steps {}
            onWheel: e => { if (!root.activeFocus) { e.accepted = false; return; } const n = wheel.take(e); if (n) root.moved(root.value + n * 0.05); }
        }
    }
    Voice { id: right; anchors.right: parent.right; side: "right"; letter: "D"; share: Math.min(1, 1 + root.value) }
    T {
        anchors.horizontalCenter: rail.horizontalCenter
        anchors.top: rail.bottom; anchors.topMargin: 6
        role: "caption"
        text: root.value === 0 ? "Centrado" : `${Math.round(Math.abs(root.value) * 100)} % hacia la ${root.value < 0 ? "izquierda" : "derecha"}`
    }
}
