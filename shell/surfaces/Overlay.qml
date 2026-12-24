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
    property bool sticky: false         // pulsar fuera no la cierra: lo decide ella
    signal outside()
    default property Component content

    readonly property bool open: Ui.open === name
    property bool alive: false
    property real progress: 0           // al abrir va parejo: cada pantalla reparte el tiempo entre sus piezas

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
            // En los primeros fotogramas se preparan sombreadores, letras y texturas. El gesto espera a que
            // pasen, con todo ya puesto pero plegado: así sale entero, sin un tirón nada más empezar.
            // El temporizador es por si la pantalla no pide fotogramas (apagada, por ejemplo).
            readonly property bool primed: warm.frames > 2
            onPrimedChanged: if (root.open) run()
            Connections {
                id: warm
                property int frames: Motion.none ? 3 : 0
                target: win.primed ? null : scope.Window.window
                function onFrameSwapped(): void { frames++; scope.Window.window?.update(); }
            }
            Timer { running: !win.primed; interval: 160; onTriggered: warm.frames = 3 }

            function run(): void {
                anim.stop();
                if (root.open && !primed) {
                    root.progress = 0.0012;
                    return;
                }
                anim.to = root.open ? 1 : 0;
                // Si se le da la vuelta a medio gesto, solo dura lo que queda por recorrer.
                anim.duration = Motion.d(root.open ? root.openMs : root.closeMs) * Math.abs(anim.to - root.progress);
                anim.easing.bezierCurve = root.open ? Motion.steady : Motion.gather;
                anim.start();
            }
            property bool awake: false
            Component.onCompleted: { awake = true; run(); }

            screen: Ui.screen
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            // Mientras se recoge ya no estorba: los clics van a lo que hay detrás.
            mask: root.open ? null : nowhere
            Region { id: nowhere }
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
                // La penumbra no espera a nadie: es la respuesta inmediata a la tecla.
                property real dusk: win.awake && root.open ? 1 : 0
                Behavior on dusk { Move { ms: root.open ? 300 : root.closeMs; curve: Motion.glide } }
                opacity: (Theme.dark ? 0.5 : 0.3) * dusk
            }
            MouseArea {
                anchors.fill: parent
                enabled: root.open
                onClicked: root.sticky ? root.outside() : Ui.hide()
            }
            FocusScope {
                id: scope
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
