// Zona pulsable con cursor de mano. `hovered` y `pressed` alimentan las microinteracciones.
import QtQuick

MouseArea {
    id: root
    property bool hovered: containsMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
}
