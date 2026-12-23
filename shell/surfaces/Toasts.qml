// Notificaciones: etiquetas de papel que caen de su cordel y se asientan.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland
import qs.core
import qs.design

LazyLoader {
    active: !Notifs.held && (Notifs.popups.length > 0 || Notifs.digest.length > 0 || Notifs.lingering)
    PanelWindow {
        id: win
        screen: Ui.focusedScreen()
        color: "transparent"
        anchors { top: true; right: true }
        implicitWidth: 440
        implicitHeight: Math.max(1, column.height + 80)
        // La columna se coloca al dibujar. Si la ventana se abriera antes de saber cuánto mide, se la vería crecer.
        Component.onCompleted: column.forceLayout()
        margins.top: 8
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "plisse-toasts"
        mask: Region { item: column }
        Column {
            id: column
            anchors { right: parent.right; rightMargin: 16 }
            y: 6
            width: 376
            spacing: 12
            move: Transition { Move { property: "y"; ms: 460 } }
            Repeater {
                model: ScriptModel { values: Notifs.popups }
                NoteCard {
                    required property var modelData
                    note: modelData
                    width: column.width
                }
            }
            // Lo que ha esperado a que se quitara la pantalla completa o el bloqueo.
            Loader { active: Notifs.digest.length > 0; visible: active; sourceComponent: Digest { width: column.width } }
        }
    }
}
