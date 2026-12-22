// La captura recién hecha: una copia en papel que se despliega en la esquina y se recoge sola.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.design

Scope {
    id: root
    property string path
    property string measure             // «1920 × 1080»
    property string place               // «~/Imágenes/Capturas»
    property bool copied: true
    property string failure             // si no está vacío, en lugar de la copia se cuenta qué ha pasado
    property bool shown: false
    property real progress: 0
    property bool held: false           // el cursor encima la retiene

    signal again()                      // otra captura con la copia anterior aún a la vista

    function present(): void { progress = 0; shown = true; again(); }
    function open(): void { Quickshell.execDetached(["xdg-open", path]); shown = false; }
    function reveal(): void {
        Quickshell.execDetached(["sh", "-c", 'command -v dolphin >/dev/null && exec dolphin --select "$1"; exec xdg-open "$(dirname "$1")"', "sh", path]);
        shown = false;
    }
    IpcHandler {
        target: "capture"
        function done(path: string, measure: string, place: string, copied: string): void {
            root.failure = "";
            root.path = path; root.measure = measure; root.place = place; root.copied = copied !== "";
            root.present();
        }
        function failed(why: string): void { root.failure = why; root.present(); }
    }
    // Hyprland lo pulsa justo antes de disparar: la copia anterior no debe salir en la foto.
    GlobalShortcut {
        appid: "plisse"
        name: "capture"
        description: "Retirar la copia de la última captura"
        onPressed: { root.shown = false; root.progress = 0; }
    }
    Timer { running: root.shown && !root.held; interval: root.failure ? 9000 : 6000; onTriggered: root.shown = false }

    LazyLoader {
        active: root.shown || root.progress > 0.001
        PanelWindow {
            screen: Ui.focusedScreen()
            color: "transparent"
            anchors { bottom: true; right: true }
            implicitWidth: card.width + 64
            implicitHeight: card.height + 64
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "plisse-capture"
            mask: Region { item: card }
            Component.onDestruction: root.held = false
            Connections { target: root; function onAgain(): void { unfolding.restart(); } }
            NumberAnimation {
                id: unfolding
                target: root; property: "progress"; running: true
                to: root.shown ? 1 : 0
                duration: Motion.d(root.shown ? 620 : 260)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.shown ? Motion.unfold : Motion.fold
                onToChanged: restart()
            }
            Pleat {
                id: card
                anchors { right: parent.right; bottom: parent.bottom; margins: 24 }
                width: 316
                height: body.height + 24
                vertical: false
                hinge: 1
                folds: 3
                bleed: 40
                progress: root.progress
                HoverHandler { onHoveredChanged: root.held = hovered }
                Sheet { anchors.fill: parent; elevation: 0.5; radius: 11; petal: 34 }
                Tap {
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: e => e.button === Qt.RightButton || root.failure ? root.shown = false : root.open()
                }
                Column {
                    id: body
                    x: 12; y: 12
                    width: parent.width - 24
                    spacing: 12
                    // Paspartú: la imagen entera, sea cual sea su proporción, y nunca más grande que al natural.
                    Rectangle {
                        visible: !root.failure
                        width: parent.width; height: 172
                        color: Theme.sunken
                        radius: 6
                        bottomRightRadius: 24
                        Masked {
                            id: photo
                            readonly property var px: root.measure.split(" × ").map(Number)
                            readonly property real fit: Math.min((parent.width - 2) / px[0], (parent.height - 2) / px[1], 1)
                            anchors.centerIn: parent
                            width: Math.max(1, px[0] * fit); height: Math.max(1, px[1] * fit)
                            source: root.failure || !root.path ? "" : "file://" + root.path.split("/").map(encodeURIComponent).join("/")
                            radii: Qt.vector4d(5, 5, width > parent.width - 24 && height > parent.height - 24 ? 23 : 5, 5)
                        }
                    }
                    Item {
                        width: parent.width
                        height: Math.max(words.height, tools.height)
                        Glyph { id: alarm; visible: root.failure !== ""; x: 4; y: 3; name: "warning"; size: 21; color: Theme.bad }
                        Column {
                            id: words
                            x: alarm.visible ? 38 : 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: (root.failure ? parent.width : tools.x) - x - 8
                            spacing: 2
                            T { width: parent.width; role: "serif"; size: 18; font.italic: !root.failure; text: root.failure ? "No se ha podido capturar" : root.copied ? "Captura copiada" : "Captura guardada" }
                            T { width: parent.width; role: "caption"; wrapMode: root.failure ? Text.Wrap : Text.NoWrap; maximumLineCount: 4; text: root.failure || (root.held ? root.place : root.measure) }
                        }
                        Row {
                            id: tools
                            visible: !root.failure
                            anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                            spacing: 2
                            Button { kind: "quiet"; icon: "eye"; text: "Abrir"; focusable: false; onClicked: root.open() }
                            Button { kind: "quiet"; icon: "folder"; focusable: false; onClicked: root.reveal() }
                        }
                    }
                }
            }
        }
    }
}
