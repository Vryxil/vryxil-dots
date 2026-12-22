// Abanico plisado que mide el tiempo. Cada varilla es una porción de la duración: las que
// ya han sonado se tiñen. Se arrastra como cualquier deslizador, pero en arco.
import QtQuick
import qs.core

Item {
    id: root
    property real value: 0              // 0..1
    property real open: 1               // 0 cerrado, 1 media vuelta
    property real slack: 0              // 0 tenso, 1 recogido
    property int ribs: 48
    property real outer: width / 2
    property real inner: outer * 0.7
    property color on: Theme.accent
    property color off: Theme.mix(Theme.raised, Theme.bloom, Theme.dark ? 0.55 : 0.6)
    property bool interactive: true
    readonly property real pointed: area.over ? area.at(area.mouseX, area.mouseY) : -1      // momento bajo el cursor, 0..1
    signal moved(real value)
    implicitHeight: outer

    property real shown: value
    // Solo se anima un salto. El avance de cada segundo es menor que una varilla: basta con un cuadro.
    Behavior on shown { enabled: !area.pressed && Math.abs(root.value - root.shown) > 0.6 / root.ribs; Move { ms: 620; curve: Motion.glide } }

    ShaderEffect {
        readonly property real air: 30              // sitio para la sombra y la varilla que sobresale
        x: root.width / 2 - root.outer - air
        y: root.height - root.outer - air
        width: (root.outer + air) * 2
        height: root.outer + air + foot
        visible: root.open > 0.002
        readonly property real open: root.open
        readonly property real progress: root.shown
        readonly property real ribs: root.ribs
        readonly property real slack: root.slack
        readonly property real inner: root.inner
        readonly property real outer: root.outer
        readonly property real touch: root.pointed < 0 ? -1 : root.pointed * root.ribs
        readonly property real grain: Theme.grain
        readonly property real strength: Theme.dark ? 0.9 : 0.62
        readonly property real foot: 1
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property color on: root.on
        readonly property color off: root.off
        readonly property color shadow: Theme.alpha(Theme.shadow, Theme.dark ? 0.9 : 0.42)
        fragmentShader: Qt.resolvedUrl("../shaders/fan.frag.qsb")
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.topMargin: -12
        enabled: root.interactive && root.open > 0.98
        hoverEnabled: true
        readonly property bool over: enabled && (pressed || containsMouse && within(mouseX, mouseY))
        cursorShape: over ? Qt.PointingHandCursor : Qt.ArrowCursor
        function radius(x: real, y: real): real { return Math.hypot(x - width / 2, height - y); }
        function within(x: real, y: real): bool { const r = radius(x, y); return r > root.inner - 6 && r < root.outer + 14; }
        function at(x: real, y: real): real { return Math.max(0, Math.min(1, Math.atan2(Math.max(0, height - y), width / 2 - x) / Math.PI)); }
        onPressed: e => { if (within(e.x, e.y)) root.moved(at(e.x, e.y)); else e.accepted = false; }
        onPositionChanged: e => { if (pressed) root.moved(at(e.x, e.y)); }
    }
}
