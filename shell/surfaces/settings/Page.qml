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

    function reveal(item: Item): void { scroller.reveal(item); }

    readonly property Item focused: Window.activeFocusItem
    onFocusedChanged: {
        // Si un control se desactiva mientras trabaja, el foco pasa a su contenedor: eso no es ir a ninguna parte.
        if (!focused || focused instanceof Loader) return;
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
            // El contenido se hunde bajo el borde en vez de cortarse a cuchillo.
            component Edge: Rectangle {
                property bool more
                property bool flip: false
                parent: scroller
                width: scroller.width - 10
                height: 40
                rotation: flip ? 180 : 0
                opacity: more ? 1 : 0
                visible: opacity > 0.01
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.alpha(Theme.paper, 0) }
                    GradientStop { position: 1; color: Theme.paper }
                }
                Behavior on opacity { Move { ms: 220 } }
            }
            Edge { more: scroller.contentY > 4; flip: true; anchors.top: parent.top }
            Edge { more: scroller.contentY < scroller.contentHeight - scroller.height - 26; anchors.bottom: parent.bottom }
        }
        Item { id: footer; Layout.fillWidth: true; Layout.topMargin: 10; Layout.rightMargin: 24; implicitHeight: childrenRect.height; visible: children.length > 0 }
    }
}
