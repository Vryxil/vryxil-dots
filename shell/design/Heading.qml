// Encabezado de grupo: serif en cursiva y una línea que continúa hasta el margen.
import QtQuick
import QtQuick.Layouts
import qs.core

RowLayout {
    property alias text: label.text
    Layout.fillWidth: true
    Layout.topMargin: 14
    spacing: 14
    T { id: label; role: "serif"; size: 20; font.italic: true; color: Theme.ink }
    Rectangle { Layout.fillWidth: true; Layout.topMargin: 6; height: 1; color: Theme.line }
}
