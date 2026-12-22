// Campo de texto sobre una línea de papel. Al enfocarlo, la línea se tiñe desde el centro.
import QtQuick
import qs.core

Item {
    id: root
    property alias text: input.text
    property alias input: input
    property string placeholder
    property string icon
    property bool serif: false
    property real size: serif ? 24 : 14
    signal accepted()
    implicitHeight: serif ? 48 : 40
    implicitWidth: 260

    function focusInput(): void { input.forceActiveFocus(); }

    Sheet {
        anchors.fill: parent
        visible: !root.serif
        color: Theme.sunken
        radius: 9
        petal: 16
    }
    Glyph {
        id: glyph
        visible: root.icon !== ""
        name: root.icon
        size: root.serif ? 20 : 16
        color: input.activeFocus ? Theme.accent : Theme.ink3
        x: root.serif ? 2 : 13
        anchors.verticalCenter: parent.verticalCenter
        Behavior on color { Tint {} }
    }
    TextInput {
        id: input
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: parent.bottom }
        anchors.leftMargin: root.icon ? (root.serif ? 34 : 38) : (root.serif ? 2 : 14)
        anchors.rightMargin: root.serif ? 2 : 14
        verticalAlignment: TextInput.AlignVCenter
        color: Theme.ink
        selectionColor: Theme.bloom
        selectedTextColor: Theme.bloomInk
        font.family: root.serif ? Theme.serif : Theme.sans
        font.pixelSize: root.size
        font.variableAxes: root.serif ? ({ wght: 300, opsz: 24 }) : ({ wght: 440 })
        clip: true
        onAccepted: root.accepted()
        cursorDelegate: Rectangle {
            width: 2
            radius: 1
            color: Theme.accent
            visible: input.activeFocus
        }
        T {
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            visible: !input.text
            role: root.serif ? "serif" : "body"
            size: root.size
            weight: root.serif ? 300 : 420
            text: root.placeholder
            color: Theme.ink3
            font.italic: root.serif
        }
    }
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 1
        visible: root.serif
        color: Theme.line
        Rectangle {
            anchors.centerIn: parent
            height: 2
            radius: 1
            color: Theme.accent
            width: input.activeFocus ? parent.width : 0
            Behavior on width { Move { ms: 520 } }
        }
    }
}
