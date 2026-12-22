// Un aviso recién llegado, en la esquina de la pantalla.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Widgets
import qs.core
import qs.design

Item {
    id: root
    property var note
    readonly property bool critical: note?.urgency === NotificationUrgency.Critical
    readonly property string picture: note?.image || ""
    readonly property string icon: note?.appIcon ? Icons.path(note.appIcon) : ""
    implicitHeight: body.implicitHeight + 28

    // Bisagra arriba: la etiqueta cae y oscila una vez.
    property real swing: Motion.none ? 1 : 0
    Component.onCompleted: swing = 1
    Behavior on swing { Move { ms: 760; curve: Motion.swing } }
    opacity: Math.min(1, swing * 3)
    transform: Rotation { origin.x: root.width / 2; origin.y: 0; axis { x: 1; y: 0; z: 0 } angle: Motion.full ? -82 * (1 - root.swing) : 0 }

    // En pantalla se retira sola, salvo las críticas; el cursor encima la retiene.
    Timer {
        running: !root.critical && !hover.hovered
        interval: root.note?.expireTimeout > 0 ? root.note.expireTimeout : 6000
        onTriggered: leave.start()
    }
    SequentialAnimation {
        id: leave
        Move { target: root; property: "swing"; to: 0; ms: 240; curve: Motion.fold }
        ScriptAction { script: Notifs.dismissPopup(root.note) }
    }
    HoverHandler { id: hover }

    Sheet {
        anchors.fill: parent
        color: Theme.paper
        elevation: 0.5
        radius: 11
        petal: 28
        border: root.critical ? Theme.bad : Theme.line
        borderOpacity: root.critical ? 1 : 0.7
    }
    Tap {
        z: -1
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            // Lo que se toca, se ha visto.
            Notifs.read([root.note]);
            const main = Notifs.main(root.note);
            e.button === Qt.RightButton || !main ? leave.start() : main.invoke();
        }
    }
    Item {
        id: badge
        x: 16; y: 15
        width: root.picture ? 46 : 22; height: width
        Masked { anchors.fill: parent; visible: root.picture !== ""; decode: 120; source: root.picture; radii: Qt.vector4d(8, 8, 18, 8) }
        IconImage { anchors.fill: parent; visible: !root.picture && root.icon !== ""; source: root.icon }
        Glyph { anchors.fill: parent; visible: !root.picture && root.icon === ""; name: root.critical ? "warning" : "bell"; size: 20; color: root.critical ? Theme.bad : Theme.accent }
    }
    Column {
        id: body
        anchors { left: badge.right; right: parent.right; leftMargin: 14; rightMargin: 16 }
        y: 13
        spacing: 3
        Item {
            width: parent.width
            height: from.implicitHeight
            T { id: from; width: parent.width - 60; role: "caption"; text: root.note?.appName || "Aviso" }
            T { anchors.right: parent.right; role: "caption"; text: Notifs.clock(root.note); visible: !hover.hovered }
            Glyph {
                anchors.right: parent.right
                visible: hover.hovered
                name: "close"; size: 14; color: shut.hovered ? Theme.ink : Theme.ink3
                Tap { id: shut; anchors.margins: -6; onClicked: root.note.dismiss() }
            }
        }
        T { width: parent.width; role: "serif"; size: 18; weight: 420; text: root.note?.summary ?? ""; wrapMode: Text.WordWrap; maximumLineCount: 2 }
        T {
            width: parent.width
            visible: text !== ""
            textFormat: Text.StyledText
            Component.onCompleted: text = Qt.binding(() => Notifs.prose(root.note))
            color: Theme.ink2
            linkColor: Theme.accent
            wrapMode: Text.Wrap
            maximumLineCount: 4
            onLinkActivated: url => { if (/^https?:/.test(url)) Qt.openUrlExternally(url); }
        }
        Row {
            spacing: 6
            topPadding: visible ? 8 : 0
            visible: acts.count > 0
            Repeater {
                id: acts
                model: Notifs.choices(root.note)
                Button { required property var modelData; implicitHeight: 30; text: modelData.text; onClicked: modelData.invoke() }
            }
        }
    }
}
