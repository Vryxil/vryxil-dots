// Fila de ajuste: qué es, qué hace y su control a la derecha.
import QtQuick
import QtQuick.Layouts
import qs.core

RowLayout {
    id: root
    property string title
    property string note
    default property alias control: slot.data
    spacing: 24
    Layout.fillWidth: true
    ColumnLayout {
        spacing: 2
        Layout.fillWidth: true
        T { role: "label"; size: 14; text: root.title; Layout.fillWidth: true; wrapMode: Text.WordWrap }
        T {
            role: "caption"
            visible: text !== ""
            text: root.note
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }
    }
    Item {
        id: slot
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: childrenRect.width
        implicitHeight: childrenRect.height
    }
}
