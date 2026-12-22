// Fila que se despliega. Plegada dice qué hay; desplegada, qué se puede hacer con ello.
import QtQuick
import QtQuick.Layouts
import qs.core

Item {
    id: root
    property string icon
    property string title
    property string note
    property color noteColor: Theme.ink3
    property bool open: false
    property bool able: true            // responde al pulsarla
    property bool lit: false            // en uso
    property bool split: false          // pulsar la fila hace otra cosa; se despliega con su flecha
    property bool foldable: true
    property bool arrives: false        // al aparecer en una lista viva, se abre hueco
    property alias lead: lead.data      // en lugar del icono
    property alias trailing: who.data
    default property alias content: body.data
    readonly property bool hot: tap.hovered || head.activeFocus
    signal pressed()
    signal unfold()
    signal settled()                    // ha terminado de desplegarse
    function focusHead(): void { head.forceActiveFocus(); }

    readonly property real closed: 60
    property real openness: open ? 1 : 0
    Behavior on openness { Move { ms: 520 } }
    onOpennessChanged: if (openness === 1 && open) settled()
    property real arrival: arrives ? 0 : 1
    Behavior on arrival { Move { ms: 420 } }
    Component.onCompleted: arrival = 1

    Layout.fillWidth: true
    implicitHeight: (closed + (body.height + 18) * openness) * arrival
    opacity: arrival
    clip: arrival < 1
    // El foco no se queda en un control que ya no se ve.
    Keys.onEscapePressed: e => { e.accepted = open; if (open) { focusHead(); unfold(); } }

    Sheet {
        width: parent.width
        height: Math.max(root.closed, parent.height)
        radius: 11
        petal: 16 + 22 * root.openness + (root.hot && !root.open ? 8 : 0)
        color: Theme.mix(root.hot && root.able ? Theme.mix(Theme.paper, Theme.raised, 0.6) : Theme.paper, Theme.raised, root.openness)
        border: Theme.mix(Theme.line, Theme.accent, Math.max(root.openness * 0.5, root.lit ? 0.55 : 0))
        borderOpacity: 0.7
        Behavior on color { enabled: root.openness === 0; Tint {} }
    }
    Item {
        id: head
        width: parent.width; height: root.closed
        activeFocusOnTab: root.able
        Keys.onReturnPressed: root.pressed()
        Keys.onSpacePressed: root.pressed()
        Ring { on: head.activeFocus; petal: 24 }
        Tap { id: tap; enabled: root.able; onClicked: root.pressed() }
        Item {
            id: lead
            x: 18; width: 20; height: 20
            anchors.verticalCenter: parent.verticalCenter
            Glyph { visible: root.icon !== ""; name: root.icon; size: 20; color: root.open || root.lit ? Theme.accent : root.able ? Theme.ink2 : Theme.ink3 }
        }
        Column {
            anchors { left: parent.left; leftMargin: 54; right: who.left; rightMargin: 20; verticalCenter: parent.verticalCenter }
            spacing: 2
            T { role: "label"; size: 14; width: parent.width; text: root.title; color: root.able ? Theme.ink : Theme.ink2 }
            T { role: "caption"; width: parent.width; visible: text !== ""; text: root.note; color: root.noteColor }
        }
        Row {
            id: who
            anchors { right: arrow.left; rightMargin: root.foldable ? 7 : 0; verticalCenter: parent.verticalCenter }
            spacing: 11
        }
        Item {
            id: arrow
            anchors { right: parent.right; rightMargin: root.foldable ? 10 : 18; verticalCenter: parent.verticalCenter }
            width: root.foldable ? 30 : 0; height: 34
            activeFocusOnTab: root.split && root.foldable
            Keys.onReturnPressed: root.unfold()
            Keys.onSpacePressed: root.unfold()
            Ring { on: arrow.activeFocus; petal: 14 }
            Glyph {
                anchors.centerIn: parent
                visible: root.foldable
                name: "down"; size: 14; color: more.hovered && root.split ? Theme.ink : Theme.ink3
                rotation: 180 * root.openness
            }
            Tap { id: more; visible: root.split && root.foldable; onClicked: root.unfold() }
        }
    }
    Pleat {
        x: 18; y: root.closed
        width: parent.width - 36
        height: body.height
        visible: root.openness > 0.001
        progress: root.openness
        folds: Math.max(2, Math.round(height / 34))
        Item { id: body; width: parent.width; height: childrenRect.height }
    }
}
