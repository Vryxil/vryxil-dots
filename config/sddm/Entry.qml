// Campo de la puerta: una ranura de papel. La línea de foco se tiñe desde el centro.
import QtQuick
import "core"
import "design"

Item {
    id: root
    property alias text: input.text
    property alias input: input
    property string placeholder
    property bool hidden: false
    signal accepted()
    width: 284
    height: 50
    opacity: enabled ? 1 : 0.6

    Plain { radius: 11; color: Theme.sunken; border.color: Theme.line }
    Sheet { anchors.fill: parent; color: Theme.sunken; radius: 11; petal: 25; border: input.activeFocus ? Theme.accent : Theme.line; borderOpacity: input.activeFocus ? 0.9 : 0.7 }
    TextInput {
        id: input
        anchors { fill: parent; leftMargin: 18; rightMargin: root.hidden ? 50 : 18 }
        verticalAlignment: TextInput.AlignVCenter
        activeFocusOnTab: true
        clip: true
        echoMode: root.hidden ? TextInput.Password : TextInput.Normal
        passwordCharacter: "•"
        passwordMaskDelay: 0
        color: Theme.ink
        selectionColor: Theme.bloom
        selectedTextColor: Theme.bloomInk
        font.family: root.hidden && text ? Theme.serif : Theme.sans        // sus puntos son redondos
        font.pixelSize: root.hidden && text ? 24 : 16
        font.letterSpacing: root.hidden && text ? 3 : 0
        font.variableAxes: ({ wght: 440 })
        inputMethodHints: root.hidden ? Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText : Qt.ImhNoAutoUppercase
        onAccepted: root.accepted()
        cursorDelegate: Rectangle { width: 2; radius: 1; color: Theme.accent; visible: input.activeFocus }
        T { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: !input.text; size: 16; text: root.placeholder; color: Theme.ink3 }
    }
}
