// Sitios: las pestañas del archivador. La de la carpeta en la que se está sobresale.
import QtQuick
import qs.core
import qs.design

FocusScope {
    id: root
    property var phase: () => 1         // reparte la entrada
    property bool slim: false           // solo los iconos
    readonly property var places: Chooser.ask?.places ?? []
    // El sitio más concreto que contiene la carpeta.
    readonly property int current: {
        const at = Chooser.folder.path + "/";
        let best = -1, size = 0;
        places.forEach((p, i) => { const own = p.path === "/" ? "/" : p.path + "/"; if (at.startsWith(own) && own.length > size) { best = i; size = own.length; } });
        return best;
    }
    property int cursor: 0
    activeFocusOnTab: true
    onActiveFocusChanged: if (activeFocus) cursor = Math.max(0, current)
    Keys.onUpPressed: cursor = Math.max(0, cursor - 1)
    Keys.onDownPressed: cursor = Math.min(places.length - 1, cursor + 1)
    Keys.onReturnPressed: Chooser.go(places[cursor].path)
    Keys.onSpacePressed: Chooser.go(places[cursor].path)
    onCursorChanged: if (items.count > cursor) flick.reveal(items.itemAt(cursor))

    Scroller {
        id: flick
        anchors.fill: parent
        contentHeight: column.height + 8
        Column {
            id: column
            width: parent.width
            topPadding: 4
            Repeater {
                id: items
                model: root.places
                Item {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool on: root.current === index
                    readonly property bool apart: index > 0 && root.places[index - 1].group !== modelData.group
                    readonly property real come: root.phase(0.28 + index * 0.018, 0.6 + index * 0.025)
                    property real pull: on ? 1 : 0
                    Behavior on pull { Move { ms: 520; curve: Motion.swing } }
                    width: column.width
                    height: 36 + (apart ? 13 : 0)
                    opacity: come
                    transform: Rotation { origin.x: 0; axis { x: 0; y: 1; z: 0 } angle: Motion.full ? -70 * (1 - tab.come) : 0 }
                    Rectangle { visible: tab.apart; x: 14; y: 6; width: parent.width - 34; height: 1; color: Theme.line; opacity: 0.8 }
                    Sheet {
                        id: paper
                        x: 0; y: tab.height - 36 + 1
                        width: parent.width - 14 + (flick.contentHeight > flick.height ? 0 : 14 * tab.pull)      // con barra al lado no hay sitio
                        height: 34
                        visible: tab.pull > 0.01 || tap.hovered || focused
                        readonly property bool focused: root.activeFocus && root.cursor === tab.index
                        radii: Qt.vector4d(9, 4 + 3 * tab.pull, 9 + 8 * tab.pull, 9)
                        color: tab.on ? Theme.bloom : Theme.raised
                        border: focused ? Theme.accent : tab.on ? Theme.mix(Theme.bloom, Theme.accent, 0.5) : Theme.line
                        borderOpacity: focused ? 1 : 0.6
                    }
                    Glyph {
                        id: icon
                        x: root.slim ? (parent.width - 14 - width) / 2 : 12
                        anchors.verticalCenter: paper.verticalCenter
                        name: tab.modelData.icon; size: 17
                        color: tab.on ? Theme.accent : tap.hovered ? Theme.ink : Theme.ink3
                        Behavior on color { Tint {} }
                    }
                    T {
                        visible: !root.slim
                        x: 39; width: parent.width - 39 - 20
                        anchors.verticalCenter: paper.verticalCenter
                        role: "label"
                        text: tab.modelData.label
                        color: tab.on ? Theme.bloomInk : tap.hovered ? Theme.ink : Theme.ink2
                        Behavior on color { Tint {} }
                    }
                    Tap { id: tap; anchors.topMargin: tab.apart ? 13 : 0; onClicked: Chooser.go(tab.modelData.path) }
                }
            }
        }
    }
}
