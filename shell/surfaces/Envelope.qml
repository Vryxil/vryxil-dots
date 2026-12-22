// El sobre de una aplicación. Con `lift` pasa de estar en el abanico, de cara, a ponerse delante, darse la vuelta,
// abrir la solapa y dejar salir la carta. Todo el gesto sale de ese único valor, así que se puede deshacer a mitad.
import QtQuick
import Quickshell.Widgets
import qs.core
import qs.design

Item {
    id: root
    property string name
    property string caption
    property string icon
    property string stamp                   // hora del matasellos
    property bool fresh: false              // trae algo sin leer
    property bool hot: false
    property real lift: 0
    default property alias letter: slot.data
    property alias desk: front2.data        // lo que va sobre el bolsillo

    readonly property real k: width / 320
    readonly property color paper: fresh ? (Theme.dark ? Theme.mix(Theme.bloom, Theme.accent, 0.16) : Theme.mix(Theme.bloom, Theme.accent, 0.10)) : Theme.dark ? Theme.mix(Theme.raised, Theme.ink, 0.06) : Theme.mix(Theme.raised, Theme.ground, 0.35)
    readonly property color ink: fresh ? Theme.bloomInk : Theme.ink
    readonly property color faint: Theme.mix(ink, paper, 0.35)
    readonly property color lining: Theme.dark ? Theme.mix(Theme.accent, Theme.ground, 0.32) : Theme.mix(Theme.accent, Theme.bloom, 0.42)

    function part(from: real, to: real): real { const t = Math.max(0, Math.min(1, (lift - from) / (to - from))); return t * t * (3 - 2 * t); }
    readonly property real flip: part(0.02, 0.44)
    readonly property real flap: part(0.40, 0.66)

    component Paper: ShaderEffect {
        property real part: 0
        property real margin: 34
        property real face: 0
        property color lining: root.lining
        property color paper: root.paper
        readonly property real radius: 9 * Math.min(1.5, root.k)
        readonly property real notch: 34 * root.k
        readonly property real shade: Theme.dark ? 1 : 0.6
        readonly property real grain: Theme.grain
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property color edge: Theme.alpha(Theme.dark ? Theme.ink : "#ffffff", Theme.dark ? 0.16 : 0.75)
        readonly property color shadow: Theme.shadow
        x: -margin; y: -margin
        width: root.width + margin * 2; height: root.height + margin * 2
        fragmentShader: Qt.resolvedUrl("../shaders/envelope.frag.qsb")
    }

    // ------------------------------------------------ de cara: remite, sello y matasellos
    Item {
        anchors.fill: parent
        visible: root.flip < 0.5
        transform: Rotation { origin.x: root.width / 2; origin.y: root.height / 2; axis { x: 0; y: 1; z: 0 } angle: 180 * root.flip }
        Paper {}
        Item {
            width: 320; height: 212
            scale: root.k
            transformOrigin: Item.TopLeft
            Paper { part: 4; margin: 6; x: 236 - margin; y: 20 - margin; width: 62 + margin * 2; height: 74 + margin * 2; paper: Theme.dark ? Theme.mix(Theme.ink, Theme.paper, 0.10) : "#fffdf9" }
            Rectangle {
                x: 241; y: 25; width: 52; height: 64; radius: 2
                topLeftRadius: 26; topRightRadius: 26
                color: root.fresh ? Theme.mix(Theme.accent, Theme.second, 0.25) : Theme.mix(Theme.second, Theme.bloom, 0.5)
                IconImage { anchors.centerIn: parent; anchors.verticalCenterOffset: 3; visible: root.icon !== ""; width: 32; height: 32; source: root.icon }
                Glyph { anchors.centerIn: parent; anchors.verticalCenterOffset: 3; visible: root.icon === ""; name: "bell"; size: 26; color: root.fresh ? Theme.accentInk : Theme.bloomInk }
            }
            // Matasellos: la hora de la última, sobre el sello.
            Item {
                x: 176; y: 26; rotation: -11; opacity: 0.62
                Repeater { model: 2; Rectangle { required property int index; x: index * 4; y: index * 4; width: 58 - index * 8; height: width; radius: width / 2; color: "transparent"; border.color: root.ink; border.width: 1.2; antialiasing: true } }
                T { width: 58; y: 21; horizontalAlignment: Text.AlignHCenter; role: "mono"; size: 12; weight: 500; color: root.ink; text: root.stamp }
                Repeater { model: 4; Rectangle { required property int index; x: 62; y: 15 + index * 8; width: 66; height: 1.2; radius: 1; color: root.ink; antialiasing: true } }
            }
            T { x: 24; y: 116; width: 260; role: "serif"; size: 30; weight: 330; font.italic: true; text: root.name; color: root.ink }
            Rectangle { x: 24; y: 158; width: 190; height: 1; color: root.ink; opacity: 0.22 }
            T { x: 24; y: 166; role: "label"; size: 13; text: root.caption; color: root.fresh ? root.ink : root.faint }
        }
    }

    // ------------------------------------------------ del revés: se abre
    Item {
        anchors.fill: parent
        visible: root.flip >= 0.5
        transform: Rotation { origin.x: root.width / 2; origin.y: root.height / 2; axis { x: 0; y: 1; z: 0 } angle: 180 * root.flip - 180 }
        Paper { part: 1 }
        Flap { visible: root.flap >= 0.5 }
        Item { id: slot; anchors.fill: parent; visible: root.flap > 0.5 }
        Paper { part: 2 }
        Item { id: front2; anchors.fill: parent; opacity: root.part(0.55, 0.85); visible: opacity > 0 }
        Flap { visible: root.flap < 0.5 }
    }
    component Flap: Item {
        width: root.width; height: root.height * 0.60
        transform: Rotation { origin.x: root.width / 2; origin.y: 0; axis { x: 1; y: 0; z: 0 } angle: 180 * root.flap }
        Paper { part: 3; height: parent.height + margin * 2; face: root.flap >= 0.5 ? 1 : 0 }
        // Lacre, solo en lo que aún no se ha leído.
        Paper {
            visible: root.fresh && root.flap < 0.5
            part: 5; margin: 8
            readonly property real d: 40 * root.k
            x: (root.width - width) / 2; y: parent.height - d * 0.78 - margin
            width: d + margin * 2; height: d + margin * 2
            lining: Theme.accent
            Mark { anchors.centerIn: parent; size: 17 * root.k; color: Theme.mix(Theme.accent, "#000000", 0.22); back: Theme.mix(Theme.accent, "#ffffff", 0.18) }
        }
    }
}
