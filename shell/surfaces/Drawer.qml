// Cajón con buscador: la base común de Aplicaciones y Portapapeles.
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.design

FocusScope {
    id: root
    property real progress: 1
    property string placeholder
    property alias query: field.text
    property alias list: list
    property alias tools: tools.data
    property alias aside: aside.data
    property alias foot: foot.data
    property string empty
    property string emptyNote
    signal chosen(var entry)
    signal key(var event)

    focus: true

    Pleat {
        width: 620
        height: Math.min(root.height - 120, 660)
        anchors.horizontalCenter: parent.horizontalCenter
        y: (root.height - height) * 0.46
        progress: root.progress
        folds: 5
        hinge: 0
        stagger: 1.1
        bleed: 56
        Sheet { anchors.fill: parent; elevation: 1; radius: 16; petal: 58 }
        MouseArea { anchors.fill: parent }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            anchors.topMargin: 16
            spacing: 14
            RowLayout {
                spacing: 14
                Field {
                    id: field
                    Layout.fillWidth: true
                    serif: true
                    icon: "search"
                    placeholder: root.placeholder
                    focus: true
                    input.focus: true
                    onTextChanged: list.currentIndex = 0
                    Keys.onPressed: e => {
                        e.accepted = true;
                        switch (e.key) {
                        case Qt.Key_Down: list.step(1); break;
                        case Qt.Key_Up: list.step(-1); break;
                        case Qt.Key_Tab: list.step(1); break;
                        case Qt.Key_Backtab: list.step(-1); break;
                        case Qt.Key_PageDown: list.step(6); break;
                        case Qt.Key_PageUp: list.step(-6); break;
                        case Qt.Key_Return: case Qt.Key_Enter: if (list.picked) root.chosen(list.picked); break;
                        default: e.accepted = false; root.key(e);
                        }
                    }
                }
                Row { id: tools; spacing: 4 }
            }
            Item { id: aside; Layout.fillWidth: true; implicitHeight: childrenRect.height; visible: children.length > 0 }
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Rolodex {
                    id: list
                    anchors.fill: parent
                    onChosen: entry => root.chosen(entry)
                }
                Column {
                    anchors.centerIn: parent
                    width: parent.width * 0.8
                    spacing: 8
                    visible: list.count === 0
                    T { width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "title"; text: root.empty }
                    T { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; role: "caption"; size: 13; text: root.emptyNote }
                }
            }
            Row { id: foot; spacing: 20; Layout.leftMargin: 2 }
        }
    }
}
