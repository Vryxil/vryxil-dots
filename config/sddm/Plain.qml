// Suplente de una hoja cuando Qt dibuja sin sombreadores (QT_QUICK_BACKEND=software):
// la entrada nunca puede quedarse sin sitio donde escribir la contraseña.
import QtQuick

Rectangle {
    anchors.fill: parent
    visible: GraphicsInfo.api === GraphicsInfo.Software
}
