// Página de Ajustes: título grande y contenido desplazable. El control enfocado siempre queda a la vista.
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.design

FocusScope {
    id: root
    property string title
    property string lead
    property alias footer: footer.data
    default property alias content: column.data

    readonly property Item focused: Window.activeFocusItem
    onFocusedChanged: {
        for (let i = focused; i; i = i.parent)
            if (i === column) { scroller.reveal(focused); return; }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors { leftMargin: 40; rightMargin: 16; topMargin: 30; bottomMargin: 22 }
        spacing: 4
        T { role: "display"; size: 46; text: root.title }
        T { visible: root.lead !== ""; role: "body"; color: Theme.ink2; text: root.lead; wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.rightMargin: 24; Layout.bottomMargin: 4 }
        Scroller {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 8
            contentHeight: column.implicitHeight + 24
            ColumnLayout {
                id: column
                width: scroller.width - 24
                spacing: 16
            }
        }
        Item { id: footer; Layout.fillWidth: true; Layout.rightMargin: 24; implicitHeight: childrenRect.height; visible: children.length > 0 }
    }
}
