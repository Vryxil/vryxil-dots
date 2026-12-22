// Botón. Al acercar el cursor, la esquina de pétalo se abre un poco más.
import QtQuick
import qs.core

Item {
    id: root
    property string text
    property string icon
    property string kind: "plain"       // plain | solid | quiet | danger
    property bool current: false
    property bool focusable: true
    signal clicked()
    readonly property bool hot: tap.hovered || activeFocus
    readonly property bool strong: kind === "solid" || current
    readonly property color fg: strong ? Theme.accentInk : !enabled ? Theme.ink3 : kind === "danger" ? (hot ? Theme.badInk : Theme.bad) : hot ? Theme.ink : Theme.ink2

    implicitHeight: 38
    implicitWidth: Math.max(implicitHeight, row.implicitWidth + (text ? 32 : 18))
    activeFocusOnTab: focusable
    opacity: enabled ? 1 : 0.55
    scale: tap.pressed ? 0.97 : 1
    Behavior on scale { Move { ms: 180 } }
    Keys.onReturnPressed: clicked()
    Keys.onSpacePressed: clicked()

    Sheet {
        anchors.fill: parent
        visible: root.kind !== "quiet" || root.hot || root.current
        color: root.strong ? Theme.accent : root.kind === "danger" && root.hot ? Theme.bad : root.hot ? Theme.raised : Theme.paper
        border: root.activeFocus ? Theme.accent : root.strong ? Theme.accent : Theme.line
        borderOpacity: root.activeFocus ? 1 : 0.8
        radius: 9
        petal: root.hot ? root.height * 0.5 : 14
        Behavior on petal { Move { ms: 320; curve: Motion.swing } }
        Behavior on color { Tint {} }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Glyph {
            visible: root.icon !== ""
            name: root.icon
            size: 17
            color: root.fg
            anchors.verticalCenter: parent.verticalCenter
        }
        T {
            visible: root.text !== ""
            role: "label"
            text: root.text
            color: root.fg
            anchors.verticalCenter: parent.verticalCenter
        }
    }
    Tap { id: tap; onClicked: root.clicked() }
}
