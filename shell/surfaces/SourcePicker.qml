// Con qué aplicación trabaja el reproductor. Fichas plegadas; la que manda se despliega y dice qué suena en ella.
import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.design

Row {
    id: root
    property real room: 560
    readonly property real slim: 50
    readonly property real wide: Math.min(236, room - (slim + spacing) * Media.players.length)
    spacing: 8

    component Leaf: Item {
        id: leaf
        property bool on
        property bool lit: false            // suena, o es la que sigue el automático
        property string name
        property string note
        default property alias face: face.data
        signal picked()
        readonly property bool hot: tap.hovered || activeFocus
        property real open: on ? 1 : 0
        Behavior on open { Move { ms: 520; curve: Motion.glide } }
        width: root.slim + (root.wide - root.slim) * open
        height: root.slim
        activeFocusOnTab: true
        Keys.onReturnPressed: picked()
        Keys.onSpacePressed: picked()
        scale: tap.pressed ? 0.96 : 1
        Behavior on scale { Move { ms: 260; curve: Motion.swing } }
        Sheet {
            anchors.fill: parent
            // Plegada es un arco; al desplegarse, una hoja con su esquina abierta.
            radii: Qt.vector4d(25 - 15 * leaf.open, 25 - 15 * leaf.open, 8 + 14 * leaf.open, 8 + 2 * leaf.open)
            color: Theme.mix(leaf.hot ? Theme.raised : Theme.mix(Theme.paper, Theme.raised, 0.5), Theme.bloom, leaf.open)
            border: leaf.on || leaf.activeFocus ? Theme.accent : Theme.line
            borderOpacity: leaf.on ? 0.7 : 1
        }
        Item { id: face; x: (root.slim - 26) / 2; y: x; width: 26; height: 26 }
        Rectangle {
            // Sonando: un punto al pie de la ficha.
            x: root.slim / 2 - width / 2; y: 43
            width: leaf.lit ? 5 : 0; height: width; radius: 3
            color: leaf.on ? Theme.bloomInk : Theme.accent
            Behavior on width { Move { ms: 320; curve: Motion.swing } }
        }
        Item {
            x: root.slim - 1; width: Math.max(0, leaf.width - x - 10); height: parent.height
            clip: true
            visible: leaf.open > 0.02
            opacity: Math.max(0, leaf.open * 1.6 - 0.6)
            Column {
                width: root.wide - root.slim - 10
                anchors.verticalCenter: parent.verticalCenter
                T { width: parent.width; role: "label"; text: leaf.name; color: Theme.bloomInk }
                T { width: parent.width; role: "caption"; size: 11; text: leaf.note; color: Theme.bloomInk; opacity: 0.8 }
            }
        }
        Ring { on: leaf.activeFocus; petal: 20 }
        Tap { id: tap; onClicked: leaf.picked() }
    }

    Leaf {
        on: Media.automatic
        name: "Lo que suene"
        note: Media.player ? `Ahora, ${Media.source}` : ""
        onPicked: Media.pick(null)
        Glyph { anchors.centerIn: parent; name: "follow"; size: 21; color: parent.parent.on ? Theme.bloomInk : Theme.ink2 }
    }
    Repeater {
        model: ScriptModel { values: Media.players }
        Leaf {
            id: item
            required property var modelData
            on: !Media.automatic && modelData === Media.player
            lit: modelData.isPlaying
            name: modelData.identity
            note: (modelData.isPlaying ? "" : "En pausa · ") + (modelData.trackTitle || "sin título")
            // La elegida, pulsada otra vez, trae su ventana.
            onPicked: { if (!on) Media.pick(modelData); else if (modelData.canRaise) { modelData.raise(); Ui.hide(); } }
            IconImage { id: icon; anchors.fill: parent; source: Icons.app([item.modelData.desktopEntry, item.modelData.identity]); visible: source.toString() !== ""; opacity: item.modelData === Media.player || item.hot ? 1 : 0.72 }
            Glyph { anchors.centerIn: parent; visible: !icon.visible; name: "music"; size: 21; color: item.on ? Theme.bloomInk : Theme.ink2 }
        }
    }
}
