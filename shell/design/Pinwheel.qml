// Molinillo de papel. `power` dice cuánto se despliega: 0 es un capullo y 1, todas las aspas al viento.
// `gust()` le da un soplo: gira, se va parando y, quieto, no pide ni un fotograma.
import QtQuick
import qs.core

ShaderEffect {
    id: root
    property real power: 0                  // 0…1
    property real grown: 1                  // al llegar crece desde un capullo
    property real turn: 0                   // giro añadido, en vueltas
    property bool asleep: false             // nadie lo mueve: papel sin teñir
    property real radius: 200
    function gust(turns: real, ms: int): void {
        if (!Motion.full) return;
        wind.ms = ms;
        goal += turns;
    }

    property real goal: 0
    property real spun: goal
    Behavior on spun { Move { id: wind } }
    // La curva frena en proporción a lo que falta: con eso basta para saber a qué velocidad va.
    readonly property real blur: Math.min(1, Math.abs(goal - spun) * 660 / Math.max(1, wind.ms))
    property real lit: asleep ? 0 : power
    Behavior on lit { Move { ms: 620 } }
    property real spread: power
    Behavior on spread { Move { ms: 1100; curve: root.spread < root.power ? Motion.swing : Motion.unfold } }

    readonly property real angle: (spun + turn) * 2 * Math.PI
    readonly property real open: spread * Math.min(1.15, grown)
    readonly property real blades: 8
    readonly property real ribs: 4
    readonly property real outer: radius * Math.max(0.02, grown)
    readonly property real lift: radius * 0.085
    readonly property real relief: Theme.dark ? 1 : 0.7
    readonly property real grain: Theme.grain
    readonly property vector2d size: Qt.vector2d(width, height)
    // En oscuro la punta es lo más claro; en claro, lo más hondo es lo más teñido.
    readonly property color plain: Theme.dark ? Theme.mix(Theme.raised, Theme.mix(Theme.ink3, Theme.second, 0.35), 0.62) : Theme.mix(Theme.paper, Theme.mix(Theme.ink3, Theme.second, 0.4), 0.30)
    readonly property color deep: Theme.mix(Theme.mix(plain, Theme.dark ? Theme.sunken : Theme.ink3, 0.45), Theme.dark ? Theme.mix(Theme.bloom, Theme.accent, 0.22) : Theme.accent, Math.min(1, lit * 1.7))
    readonly property color high: Theme.mix(plain, Theme.dark ? Theme.accent : Theme.mix(Theme.accent, Theme.bloom, 0.42), lit)
    readonly property color other: Theme.mix(high, Theme.bloom, 0.26 * Math.min(1, lit * 2))
    readonly property color back: Theme.mix(Theme.mix(high, Theme.bloom, Theme.dark ? 0 : 0.6 * lit), Theme.dark ? "#fff6ea" : "#ffffff", 0.42)
    readonly property color edge: Theme.alpha(Theme.dark ? "#fff6ea" : "#ffffff", Theme.dark ? 0.55 : 0.8)
    readonly property color shadow: Theme.alpha(Theme.shadow, Theme.dark ? 0.8 : 0.42)
    width: Math.ceil(radius * 2.36); height: width
    fragmentShader: Qt.resolvedUrl("../shaders/pinwheel.frag.qsb")
}
