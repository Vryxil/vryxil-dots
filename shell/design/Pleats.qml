// Deslizador plisado: una fila de pliegues; los que quedan por debajo del valor se despliegan.
import QtQuick
import qs.core

Item {
    id: root
    property real value: 0              // 0..1
    property int count: 28
    property real step: 0.05
    property color color: Theme.accent
    property bool interactive: true
    property bool shy: false            // en una hoja que se desplaza: la rueda es de la hoja hasta que se toca el deslizador
    signal moved(real value)
    implicitHeight: 28
    implicitWidth: 240
    activeFocusOnTab: interactive

    property real shown: value
    Behavior on shown { enabled: !area.pressed; Move { ms: 260 } }

    function nudge(d: real): void { moved(Math.max(0, Math.min(1, value + d))); }
    Keys.onLeftPressed: nudge(-step)
    Keys.onRightPressed: nudge(step)

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        readonly property real pitch: root.width / root.count
        Repeater {
            model: root.count
            Item {
                id: leaf
                required property int index
                readonly property real on: Math.max(0, Math.min(1, root.shown * root.count - index))
                // El pliegue que está en el borde del valor sobresale: es el tirador.
                readonly property real near: Math.max(0, 1 - Math.abs(root.shown * root.count - index - 0.5) / 2.2)
                width: row.pitch
                height: root.height
                Rectangle {
                    anchors.centerIn: parent
                    width: 2 + (row.pitch - 4.5) * leaf.on
                    height: root.height * (0.42 + 0.22 * leaf.on + (area.containsMouse || area.pressed || root.activeFocus ? 0.36 : 0.18) * leaf.near)
                    radius: Math.min(width, 3)
                    color: leaf.on > 0.02 ? (leaf.index % 2 ? root.color : Theme.mix(root.color, Theme.paper, 0.22)) : Theme.line
                    Behavior on height { Move { ms: 200 } }
                }
            }
        }
    }
    Tap {
        id: area
        enabled: root.interactive
        function at(x: real): void { root.moved(Math.max(0, Math.min(1, x / width))); }
        onPressed: e => { root.forceActiveFocus(); at(e.x); }
        onPositionChanged: e => { if (pressed) at(e.x); }
        readonly property Steps wheel: Steps {}
        onWheel: e => { if (root.shy && !root.activeFocus) { e.accepted = false; return; } const n = wheel.take(e); if (n) root.nudge(n * root.step); }
    }
}
