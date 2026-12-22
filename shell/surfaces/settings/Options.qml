// Lista corta de opciones en fichas de dos columnas. La elegida se tiñe y abre su esquina.
import QtQuick
import qs.core
import qs.design

Flow {
    id: root
    property var options: []            // [{ value, label, note?, icon?, able? }]
    property var value
    property bool live: true            // se puede llegar con el teclado
    signal picked(var value)
    spacing: 8
    Repeater {
        model: root.options
        Item {
            id: tile
            required property var modelData
            readonly property bool on: modelData.value === root.value
            readonly property bool able: modelData.able ?? true
            readonly property bool hot: able && (hover.hovered || activeFocus)
            width: (root.width - 8) / 2; height: modelData.note ? 52 : 44
            opacity: able ? 1 : 0.55
            activeFocusOnTab: root.live && able
            Keys.onReturnPressed: root.picked(modelData.value)
            Keys.onSpacePressed: root.picked(modelData.value)
            Sheet {
                anchors.fill: parent
                radius: 9
                petal: tile.on ? 24 : tile.hot ? 20 : 14
                color: tile.on ? Theme.bloom : tile.hot ? Theme.mix(Theme.paper, Theme.veil, 0.7) : Theme.paper
                border: tile.on ? Theme.accent : Theme.line
                borderOpacity: 0.9
                Behavior on petal { Move { ms: 360; curve: Motion.swing } }
                Behavior on color { Tint {} }
            }
            Glyph { id: icon; visible: name !== ""; x: 14; anchors.verticalCenter: parent.verticalCenter; name: tile.modelData.icon ?? ""; size: 18; color: tile.on ? Theme.bloomInk : Theme.ink3 }
            Column {
                x: icon.visible ? 44 : 16; width: parent.width - x - 20
                anchors.verticalCenter: parent.verticalCenter
                T { role: "label"; width: parent.width; text: tile.modelData.label; color: tile.on ? Theme.bloomInk : tile.hot ? Theme.ink : Theme.ink2 }
                T { visible: text !== ""; role: "caption"; size: 11; width: parent.width; text: tile.modelData.note ?? ""; color: tile.on ? Theme.bloomInk : Theme.ink3 }
            }
            Ring { on: tile.activeFocus; petal: 22 }
            Tap { id: hover; enabled: tile.able; onClicked: root.picked(tile.modelData.value) }
        }
    }
}
