// Base de las pantallas emergentes: ocupa la pantalla enfocada, captura el
// teclado y vive solo mientras está abierta (o plegándose).
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.design

Scope {
    id: root
    required property string name
    property string namespace: "plisse-" + name
    property bool veil: true            // oscurece levemente lo que queda detrás
    property int openMs: 620
    property int closeMs: 300
    property bool linear: false         // la pantalla reparte el tiempo por su cuenta
    default property Component content

    readonly property bool open: Ui.open === name
    property bool alive: false
    property real progress: 0

    onOpenChanged: {
        if (open)
            alive = true;
        // Sin ventana todavía no hay nada que animar; arranca cuando el contenido esté listo.
        if (loader.item)
            loader.item.run();
    }

    LazyLoader {
        id: loader
        active: root.alive
        PanelWindow {
            id: win
            function run(): void {
                anim.stop();
                anim.to = root.open ? 1 : 0;
                anim.duration = Motion.d(root.open ? root.openMs : root.closeMs);
                anim.easing.bezierCurve = root.linear ? [0, 0, 1, 1, 1, 1] : root.open ? Motion.unfold : Motion.fold;
                anim.start();
            }
            Component.onCompleted: { root.progress = 0; run(); }

            screen: Ui.screen
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: root.namespace
            WlrLayershell.keyboardFocus: root.open && !Ui.trial ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            NumberAnimation {
                id: anim
                target: root
                property: "progress"
                easing.type: Easing.BezierSpline
                onFinished: if (!root.open) root.alive = false
            }
            Rectangle {
                anchors.fill: parent
                visible: root.veil
                color: Theme.shadow
                opacity: (Theme.dark ? 0.5 : 0.3) * Math.min(1, root.progress * 1.4)
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.open
                onClicked: Ui.hide()
            }
            FocusScope {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: Ui.hide()
                Loader {
                    anchors.fill: parent
                    focus: true
                    sourceComponent: root.content
                }
            }
        }
    }
}
