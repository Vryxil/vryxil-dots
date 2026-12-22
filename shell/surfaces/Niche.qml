// Un nicho: diez arcos de papel, uno dentro de otro. Se levantan de dentro afuera según lo que trabaja lo que mide.
import QtQuick
import qs.core
import qs.design

ShaderEffect {
    id: root
    property real load: 0                   // 0…1
    property real gaze: 0                   // hacia dónde queda el punto de fuga, en nichos de distancia
    property real arrival: 1                // al llegar nacen los arcos y la mirada sube desde el suelo
    property bool chosen: false
    property bool hot: false

    property real lit: chosen ? 1 : 0
    Behavior on lit { Move { ms: 520 } }
    property real near: hot && !chosen ? 1 : 0
    Behavior on near { Move { ms: 260 } }

    readonly property real rings: 10
    readonly property real grown: rings * arrival - 2.5 * (1 - Math.min(1, arrival * 3))      // por debajo de cero, ni la puerta
    readonly property real raised: rings * Math.max(0, Math.min(1, load))
    readonly property vector2d size: Qt.vector2d(width, height)
    readonly property real door: 15
    readonly property real pitch: 6.7
    readonly property vector2d drift: Qt.vector2d(-2.9 * Math.tanh(gaze * 0.7), -4.6 + 6 * (1 - arrival))
    readonly property vector2d center: Qt.vector2d(width / 2 - drift.x * rings, 146)
    readonly property vector2d foot: Qt.vector2d(236, 4.6)
    readonly property real relief: Theme.dark ? 1 : 0.62
    readonly property real grain: Theme.grain
    readonly property color plain: Theme.dark ? Theme.mix(Theme.paper, Theme.ink3, 0.13 + 0.04 * lit + 0.05 * near) : Theme.mix(Theme.paper, Theme.bloom, 0.24 + 0.2 * near)
    readonly property color deep: Theme.dark ? Theme.mix(Theme.mix(Theme.raised, Theme.second, 0.30), Theme.mix(Theme.bloom, Theme.accent, 0.25), lit) : Theme.mix(Theme.mix(Theme.bloom, Theme.ink3, 0.45), Theme.mix(Theme.accent, Theme.bloom, 0.22), lit)
    readonly property color high: Theme.dark ? Theme.mix(Theme.mix(Theme.ink3, Theme.second, 0.45), Theme.accent, lit) : Theme.mix(Theme.mix(Theme.bloom, Theme.paper, 0.2), Theme.mix(Theme.bloom, Theme.accent, 0.2), lit)
    readonly property color hollow: Theme.dark ? Theme.mix(Theme.sunken, Theme.bloom, 0.10 + 0.3 * lit) : Theme.mix(Theme.mix(Theme.ink2, Theme.ink3, 0.4), Theme.accent, 0.25 + 0.5 * lit)
    readonly property color edge: Theme.alpha(Theme.dark ? "#fff6ea" : "#ffffff", Theme.dark ? 0.55 : 0.9)
    readonly property color shadow: Theme.alpha(Theme.shadow, Theme.dark ? 0.8 : 0.42)
    fragmentShader: Qt.resolvedUrl("../shaders/niche.frag.qsb")
}
