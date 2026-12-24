// Cuenta atrás al probar una configuración de pantalla. Aparece en todos los
// monitores: aunque uno se quede a oscuras, el aviso se ve en otro. Quien
// deshace de verdad es el guardián, un proceso aparte.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.core
import qs.design

Scope {
    id: root
    property var data: null
    property real left: 0
    readonly property bool active: data !== null
    property bool alive: false          // sigue en pantalla: abierta, o plegándose tras responder
    onActiveChanged: { Ui.trial = active; if (active) alive = true; }
    Timer { running: root.alive && !root.active; interval: Motion.d(440); onTriggered: root.alive = false }

    function read(text: string): void {
        try {
            const next = JSON.parse(text);
            const rest = next.until - Date.now() / 1000;
            data = rest > 0 ? next : null;
            left = Math.max(0, rest);
        } catch (e) { data = null; }
    }
    function answer(keep: bool): void {
        Quickshell.execDetached([Config.bin, "display", keep ? "confirm" : "revert"]);
    }

    // Quickshell no vigila archivos que aún no existen, así que `plisse display` avisa por IPC
    // al empezar y al terminar cada prueba.
    FileView {
        id: file
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/plisse/display-trial.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.read(text())
        onLoadFailed: root.data = null
    }
    IpcHandler {
        target: "trial"
        function refresh(): void { file.reload(); }
    }
    Timer {
        running: root.active
        repeat: true
        interval: 250
        onTriggered: {
            root.left = Math.max(0, root.data.until - Date.now() / 1000);
            if (root.left <= 0)
                root.data = null;
        }
    }

    Variants {
        model: root.alive ? Quickshell.screens : []
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "plisse-trial"
            // Todas las copias aceptan Intro y Escape: al cambiar la disposición el foco puede saltar de monitor.
            WlrLayershell.keyboardFocus: root.active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: root.active ? null : nowhere
            Region { id: nowhere }
            property real progress: 0
            Component.onCompleted: progress = Qt.binding(() => root.active ? 1 : 0)
            Crease on progress { ms: 560 }

            Rectangle { anchors.fill: parent; color: Theme.shadow; opacity: 0.55 * win.progress }
            FocusScope {
                anchors.fill: parent
                focus: true
                Keys.onReturnPressed: root.answer(true)
                Keys.onEnterPressed: root.answer(true)
                Keys.onEscapePressed: root.answer(false)
                Pleat {
                    anchors.centerIn: parent
                    width: Math.min(480, win.width - 40)
                    height: 268
                    progress: win.progress
                    folds: 4
                    bleed: 56
                    hinge: 0.5
                    Sheet { anchors.fill: parent; elevation: 1; radius: 16; petal: 58 }
                    Column {
                        anchors { fill: parent; margins: 32 }
                        spacing: 10
                        T { role: "title"; size: 32; text: "¿Se ve bien?" }
                        T { width: parent.width; wrapMode: Text.WordWrap; color: Theme.ink2; text: "Si no respondes, la pantalla vuelve sola a como estaba." }
                        Item { width: 1; height: 6 }
                        Pleats {
                            width: parent.width
                            height: 30
                            interactive: false
                            count: Math.max(1, root.data?.timeout ?? 15)
                            value: root.left / Math.max(1, root.data?.timeout ?? 15)
                        }
                        Item { width: 1; height: 6 }
                        Row {
                            anchors.right: parent.right
                            spacing: 8
                            Button { text: `Volver atrás (${Math.ceil(root.left)})`; onClicked: root.answer(false) }
                            Button { text: "Conservar"; kind: "solid"; focus: true; onClicked: root.answer(true) }
                        }
                    }
                }
            }
        }
    }
}
