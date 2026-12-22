// Contorno del foco de teclado: separado del borde para no confundirse con «elegido».
import QtQuick
import qs.core

Rectangle {
    property bool on: parent?.activeFocus ?? false
    property real petal: radius
    anchors { fill: parent; margins: -4 }
    radius: 14
    bottomRightRadius: petal
    color: "transparent"
    border { width: 2; color: Theme.ink }
    opacity: on ? 0.75 : 0
    scale: on ? 1 : 1.03
    visible: opacity > 0.01
    Behavior on opacity { Move { ms: 200 } }
    Behavior on scale { Move { ms: 320; curve: Motion.swing } }
}
