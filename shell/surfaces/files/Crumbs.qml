// El camino hasta la carpeta. Cada tramo es un doblez; si no caben todos, los primeros quedan bajo los demás.
import QtQuick
import qs.core
import qs.design

Item {
    id: root
    implicitHeight: 34
    clip: true
    // Los tramos que ya estaban se quedan donde están; solo se despliegan los nuevos.
    property var known: ({})
    Connections {
        target: Chooser
        function onArrived(): void { const next = {}; for (const c of Chooser.folder.crumbs) next[c.path] = true; root.known = next; }
    }
    Row {
        id: row
        x: Math.min(0, root.width - width)
        Behavior on x { Move { ms: 380 } }
        Repeater {
            model: Chooser.folder.crumbs
            Item {
                id: crumb
                required property var modelData
                required property int index
                readonly property bool last: index === Chooser.folder.crumbs.length - 1
                property bool fresh: false
                property real come: 1
                Component.onCompleted: if (!root.known[modelData.path]) { come = 0; fresh = true; come = 1; }
                Behavior on come { enabled: crumb.fresh; Move { ms: 420 } }
                width: (label.width + (last ? 14 : 30)) * (Motion.full ? come : 1)
                height: root.height
                opacity: come
                T {
                    id: label
                    x: 7
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, crumb.last ? 420 : 190)
                    role: crumb.last ? "serif" : "label"
                    size: crumb.last ? 20 : 13
                    font.italic: crumb.last
                    text: crumb.modelData.label
                    color: crumb.last ? Theme.ink : tap.hovered ? Theme.ink : Theme.ink3
                    Behavior on color { Tint {} }
                }
                Rectangle {
                    visible: !crumb.last && tap.hovered
                    x: 7; y: root.height - 6; width: label.width; height: 1; color: Theme.accent
                }
                Glyph {
                    visible: !crumb.last
                    x: crumb.width - 17
                    anchors.verticalCenter: parent.verticalCenter
                    name: "right"; size: 11; color: Theme.ink3; opacity: 0.7
                }
                Tap { id: tap; enabled: !crumb.last; onClicked: Chooser.go(crumb.modelData.path, Chooser.folder.crumbs[crumb.index + 1].label) }
            }
        }
    }
    // Lo que no cabe se pierde bajo el borde, no se corta.
    Rectangle {
        visible: row.x < 0
        width: 36; height: parent.height
        gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Theme.paper } GradientStop { position: 1; color: Theme.alpha(Theme.paper, 0) } }
    }
}
