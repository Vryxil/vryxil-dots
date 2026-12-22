// Un farolillo: cuelga de su hilo, se despliega cuanto más trabaja lo que mide, y se enciende con él.
import QtQuick
import qs.core
import qs.design

Item {
    id: root
    property int kind: 0
    property real level: 0                  // 0…1
    property real cord: 60                  // hilo con el farol desplegado del todo
    // Recogido cuelga más abajo: así el conjunto queda equilibrado trabaje mucho o poco.
    readonly property real drop: cord + reach * (1 - Math.max(0, level) * spread) * 0.4
    property real radius: 74
    property real arrival: 1                // 0 arriba, fuera de la vista; 1 colgado
    property real spread: 1                 // 0 recogido, 1 a su medida
    property real sway: 0                   // grados
    property bool chosen: false
    property bool hot: false
    readonly property real reach: 186       // alto con el 100 %
    readonly property real body: 32 + reach * Math.max(0, level) * spread
    readonly property real foot: drop + body            // dónde acaba el papel
    readonly property real hang: -(drop + body + 60) * (1 - arrival)

    property real lit: chosen ? 1 : 0
    Behavior on lit { Move { ms: 520 } }
    property real near: hot && !chosen ? 1 : 0
    Behavior on near { Move { ms: 260 } }

    transform: [
        Rotation { origin.x: root.width / 2; origin.y: -40; angle: root.sway },
        Translate { y: root.hang }
    ]

    // Hilo y casquillo.
    Rectangle { x: root.width / 2 - 0.6; y: -60; width: 1.2; height: root.drop + 58; color: Theme.ink3; opacity: 0.7; antialiasing: true }
    ShaderEffect {
        readonly property real margin: 76
        x: root.width / 2 - width / 2
        y: root.drop - head
        width: root.radius * 2.2 + margin * 2
        height: head + root.body + 96
        readonly property real head: 60
        readonly property real kind: root.kind
        readonly property real body: root.body
        readonly property real radius: root.radius
        readonly property real open: Math.min(1, root.body / (root.reach * 0.9))
        readonly property real glow: Math.min(1, (0.20 + 0.66 * Math.pow(Math.max(0, root.level), 0.6) + 0.20 * root.lit + 0.10 * root.near) * root.spread)
        readonly property real ribs: 13
        readonly property real grain: Theme.grain
        readonly property real shade: Theme.dark ? 0.55 : 0.20
        readonly property real relief: Theme.dark ? 1 : 0.58
        readonly property real pad0: 0
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property color paper: Theme.dark ? Theme.mix(Theme.mix(Theme.raised, Theme.second, 0.34), Theme.accent, 0.10 + 0.22 * root.lit) : Theme.mix(Theme.mix("#fbf0e8", Theme.bloom, 0.18 + 0.3 * root.near), Theme.mix(Theme.bloom, Theme.accent, 0.10), root.lit)
        readonly property color warm: Theme.dark ? "#ffe9cf" : "#fff1dc"
        readonly property color lit: Theme.alpha(Theme.mix(warm, Theme.dark ? Theme.accent : Theme.bloom, 0.06 + (Theme.dark ? 0.32 : 0.55) * root.lit), Theme.dark ? 1 : 0.8)
        readonly property color edge: Theme.alpha(Theme.dark ? "#fff6ea" : "#ffffff", 0.8)
        readonly property color shadow: Theme.shadow
        fragmentShader: Qt.resolvedUrl("../shaders/lantern.frag.qsb")
    }
    Rectangle { x: root.width / 2 - width / 2; y: root.drop - 11; width: 20; height: 5; radius: 2.5; color: Theme.mix(Theme.ink3, Theme.paper, 0.25) }
    // Borla.
    Item {
        x: root.width / 2; y: root.foot + 2
        Rectangle { x: -0.6; width: 1.2; height: 17; color: Theme.mix(Theme.accent, Theme.ink3, 0.5) }
        Rectangle { x: -3.5; y: 14; width: 7; height: 7; radius: 3.5; color: Theme.mix(Theme.accent, Theme.ink2, 0.2) }
        Repeater { model: 5; Rectangle { required property int index; x: -3.6 + index * 1.6; y: 20; width: 1; height: 13 - Math.abs(index - 2); color: Theme.mix(Theme.accent, Theme.ink3, index % 2 ? 0.55 : 0.2) } }
    }
}
