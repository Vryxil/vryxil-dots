// Intensidad de la señal: tres arcos, uno dentro de otro, que se encienden de dentro afuera.
import QtQuick
import qs.core

Item {
    id: root
    property real strength: 0           // 0–1
    property real size: 20
    property color color: Theme.ink2
    readonly property int level: strength <= 0 ? 0 : strength < 0.4 ? 1 : strength < 0.7 ? 2 : 3
    implicitWidth: size; implicitHeight: size
    Repeater {
        model: 3
        Glyph {
            required property int index
            name: "arch-" + (index + 1)
            size: root.size
            color: root.color
            opacity: index < root.level ? 1 : 0.24
            Behavior on opacity { Move { ms: 320 } }
        }
    }
}
