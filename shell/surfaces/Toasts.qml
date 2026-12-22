// Notificaciones: etiquetas de papel que caen de su cordel y se asientan.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland
import qs.core
import qs.design

LazyLoader {
    active: Notifs.popups.length > 0 || Notifs.lingering
    PanelWindow {
        id: win
        screen: Ui.focusedScreen()
        color: "transparent"
        anchors { top: true; right: true }
        implicitWidth: 440
        implicitHeight: Math.max(1, column.height + 80)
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
                    toast: true
                }
            }
        }
    }
}
