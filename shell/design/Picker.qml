// Desplegable: la lista se abre como una hoja plisada bajo el botón. Se maneja con flechas y Enter.
import QtQuick
import QtQuick.Templates as C
import qs.core

Item {
    id: root
    property var options: []            // [{ value, label, note? }]
    property var value
    property string placeholder: "Elegir"
    signal picked(var value)
    readonly property int index: options.findIndex(o => o.value === value)
    implicitWidth: 220
    implicitHeight: 38
    activeFocusOnTab: true
    function show(): void { list.currentIndex = Math.max(0, index); popup.open(); }
    Keys.onSpacePressed: show()
    Keys.onReturnPressed: show()

    Sheet {
        anchors.fill: parent
        radius: 9
        petal: tap.hovered || popup.opened ? 19 : 14
        color: tap.hovered || popup.opened ? Theme.raised : Theme.paper
        border: root.activeFocus || popup.opened ? Theme.accent : Theme.line
        borderOpacity: root.activeFocus ? 1 : 0.8
        Behavior on petal { Move { ms: 320; curve: Motion.swing } }
    }
    T {
        x: 14
        width: parent.width - 46
        anchors.verticalCenter: parent.verticalCenter
        role: "label"
        text: root.options[root.index]?.label ?? root.placeholder
    }
    Glyph {
        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
        name: "down"; size: 14; color: Theme.ink3
        rotation: popup.opened ? 180 : 0
        Behavior on rotation { Move { ms: 380; curve: Motion.swing } }
    }
    Tap { id: tap; onClicked: { root.forceActiveFocus(); popup.opened ? popup.close() : root.show(); } }

    C.Popup {
        id: popup
        property real unfolded: 0
        y: root.height + 6
        width: root.width
        height: Math.min(300, list.contentHeight + 12)
        // Si no cabe debajo, se abre hacia arriba.
        onAboutToShow: y = root.mapToItem(null, 0, 0).y + root.height + height + 60 > (root.Window.height || 1000) ? -height - 6 : root.height + 6
        focus: true
        closePolicy: C.Popup.CloseOnEscape | C.Popup.CloseOnPressOutsideParent
        enter: Transition { Move { property: "unfolded"; from: 0; to: 1; ms: 340; curve: Motion.steady } }
        exit: Transition { Move { property: "unfolded"; to: 0; ms: 220; curve: Motion.gather } }
        contentItem: Pleat {
            progress: popup.unfolded
            folds: 3
            bleed: 40
            hinge: popup.y < 0 ? 1 : 0
            Sheet { anchors.fill: parent; elevation: 0.55; color: Theme.raised; radius: 10; petal: 24 }
            ListView {
                id: list
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                focus: true
                model: root.options
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: Motion.d(200)
                Glide { view: list }
                Keys.onReturnPressed: { root.picked(root.options[currentIndex].value); popup.close(); }
                Keys.onSpacePressed: { root.picked(root.options[currentIndex].value); popup.close(); }
                highlight: Rectangle { color: Theme.bloom; radius: 6; bottomRightRadius: 13 }
                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 34
                    T {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 20 - note.width
                        role: "label"
                        text: row.modelData.label
                        color: row.ListView.isCurrentItem ? Theme.bloomInk : Theme.ink2
                    }
                    T {
                        id: note
                        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                        role: "caption"
                        text: row.modelData.note ?? ""
                    }
                    Tap {
                        onEntered: list.currentIndex = row.index
                        onClicked: { root.picked(row.modelData.value); popup.close(); }
                    }
                }
            }
        }
    }
}
