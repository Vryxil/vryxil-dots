// Tecla y lo que hace. Un espacio separa dos teclas; uno duro (\u00a0) queda dentro del nombre de una.
import QtQuick
import qs.core

Row {
    id: root
    property string keys
    property string does
    property color ink: Theme.ink3
    spacing: 7
    Repeater {
        model: root.keys.split(" ")
        Item {
            id: cap
            required property string modelData
            width: Math.max(22, label.implicitWidth + 12)
            height: 20
            anchors.verticalCenter: parent?.verticalCenter
            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.color: Theme.alpha(root.ink, 0.45)
                radius: 5
            }
            readonly property string arrow: ({ "←": "left", "→": "right", "↑": "up", "↓": "down" })[modelData] ?? ""
            T { id: label; anchors.centerIn: parent; role: "caption"; size: 11; weight: 560; text: cap.arrow ? "" : cap.modelData; color: root.ink }
            Glyph { anchors.centerIn: parent; visible: cap.arrow !== ""; name: cap.arrow || "left"; size: 11; stroke: 1.8; color: root.ink }
        }
    }
    T { visible: text !== ""; role: "caption"; text: root.does; color: root.ink; anchors.verticalCenter: parent.verticalCenter }
}
