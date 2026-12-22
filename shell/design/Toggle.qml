// Interruptor: una puerta en arco que gira y deja ver la luz de dentro.
import QtQuick
import qs.core

Item {
    id: root
    property bool checked: false
    signal toggled(bool on)
    implicitWidth: 46
    implicitHeight: 28
    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.5
    Keys.onSpacePressed: toggled(!checked)
    Keys.onReturnPressed: toggled(!checked)

    property real turn: checked ? 1 : 0
    Behavior on turn { Move { ms: 460; curve: Motion.swing } }

    Sheet {
        anchors.fill: parent
        radii: Qt.vector4d(14, 14, 7, 7)
        color: root.checked ? Theme.accent : Theme.sunken
        border: root.activeFocus ? Theme.accent : root.checked ? Theme.accent : Theme.ink3
        borderOpacity: root.activeFocus ? 1 : 0.6
        Behavior on color { Tint {} }
    }
    Sheet {
        width: 18
        height: 20
        y: 5
        x: 5 + 18 * root.turn
        radii: Qt.vector4d(9, 9, 3, 3)
        color: root.checked ? Theme.accentInk : Theme.ink2
        borderOpacity: 0
        transform: Rotation {
            origin.x: 9; origin.y: 10
            axis { x: 0; y: 1; z: 0 }
            angle: 180 * root.turn
        }
    }
    Tap { onClicked: { root.forceActiveFocus(); root.toggled(!root.checked); } }
}
