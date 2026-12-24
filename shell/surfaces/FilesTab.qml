// El selector de archivos, recogido: una lengüeta al pie de la pantalla mientras se mira otra cosa. Al pulsarla vuelve.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.design

LazyLoader {
    id: root
    readonly property bool on: Chooser.busy && Chooser.aside
    property bool alive: false
    onOnChanged: if (on) alive = true
    active: alive
    PanelWindow {
        id: win
        property real rise: 0
        readonly property bool up: root.on
        onUpChanged: go()
        Component.onCompleted: go()
        function go(): void { lift.to = up ? 1 : 0; lift.curve = up ? Motion.swing : Motion.fold; lift.ms = up ? 520 : 200; lift.restart(); }
        Move { id: lift; target: win; property: "rise"; onFinished: if (!win.up) root.alive = false }

        screen: Ui.screen
        color: "transparent"
        anchors.bottom: true
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: 420; implicitHeight: 96
        mask: Region { item: tab }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "plisse-files-tab"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Item {
            id: tab
            width: Math.min(360, row.implicitWidth + 62); height: 50
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height * win.rise + 4
            Sheet { anchors.fill: parent; elevation: 0.6; radii: Qt.vector4d(16, 16, 4, 4); color: tap.hovered ? Theme.raised : Theme.paper; border: Theme.accent; borderOpacity: 0.5 }
            Tap { id: tap; onClicked: Chooser.untuck() }
            Row {
                id: row
                x: 18; anchors.verticalCenter: parent.verticalCenter
                spacing: 11
                Glyph { anchors.verticalCenter: parent.verticalCenter; name: "folder"; size: 18; color: Theme.accent }
                T { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 270); role: "label"; text: "Volver a " + (Chooser.mode === "save" ? "guardar" : "elegir") + (Chooser.name ? ` «${Chooser.name}»` : ""); elide: Text.ElideMiddle }
            }
            Item {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                width: 30; height: 30
                Glyph { anchors.centerIn: parent; name: "close"; size: 13; color: no.hovered ? Theme.ink : Theme.ink3 }
                Tap { id: no; onClicked: Chooser.cancel() }
            }
        }
    }
}
