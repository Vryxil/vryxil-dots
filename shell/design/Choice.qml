// Selector de una opción entre varias. La elegida se despliega; las demás quedan plegadas a su lado.
import QtQuick
import qs.core

Item {
    id: root
    property var options: []            // [{ value, label, icon? }]
    property var value
    signal picked(var value)
    readonly property int index: options.findIndex(o => o.value === value)
    implicitHeight: 38
    implicitWidth: row.implicitWidth + 8
    activeFocusOnTab: true
    function go(d: int): void {
        const n = Math.max(0, Math.min(options.length - 1, index + d));
        if (n !== index)
            picked(options[n].value);
    }
    Keys.onLeftPressed: go(-1)
    Keys.onRightPressed: go(1)

    Sheet {
        anchors.fill: parent
        color: Theme.sunken
        radius: 10
        petal: 18
        border: root.activeFocus ? Theme.accent : Theme.line
        borderOpacity: root.activeFocus ? 1 : 0.8
    }
    Sheet {
        readonly property Item target: items.count > 0 && root.index >= 0 ? items.itemAt(root.index) : null
        visible: target !== null
        x: 4 + (target?.x ?? 0)
        y: 4
        width: target?.width ?? 0
        height: parent.height - 8
        radius: 7
        petal: 15
        color: Theme.bloom
        border: Theme.accent
        borderOpacity: 0.35
        Behavior on x { Move { ms: 420; curve: Motion.swing } }
        Behavior on width { Move { ms: 420 } }
    }
    Row {
        id: row
        x: 4
        height: parent.height
        Repeater {
            id: items
            model: root.options
            Item {
                id: opt
                required property var modelData
                required property int index
                readonly property bool on: index === root.index
                width: content.implicitWidth + 28
                height: row.height
                Row {
                    id: content
                    anchors.centerIn: parent
                    spacing: 7
                    Glyph {
                        visible: !!opt.modelData.icon
                        name: opt.modelData.icon ?? ""
                        size: 16
                        color: label.color
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    T {
                        id: label
                        role: "label"
                        text: opt.modelData.label
                        color: opt.on ? Theme.bloomInk : tap.hovered ? Theme.ink : Theme.ink2
                        Behavior on color { Tint {} }
                    }
                }
                Tap { id: tap; onClicked: root.picked(opt.modelData.value) }
            }
        }
    }
}
