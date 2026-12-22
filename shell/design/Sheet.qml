// Hoja de papel: fondo de cualquier superficie. Una esquina amplia (el pétalo)
// y tres discretas, sombra propia y grano. Sin texturas ni desenfoques.
import QtQuick
import qs.core

Item {
    id: root
    property color color: Theme.paper
    property color border: Theme.line
    property real borderOpacity: Theme.dark ? 0.7 : 0.55
    property real elevation: 0          // 0 apoyada, 1 flotando
    property real radius: 12
    property real petal: radius         // esquina amplia, abajo a la derecha
    property vector4d radii: Qt.vector4d(radius, radius, petal, radius)
    property real shade: Theme.dark ? 0.9 : 0.42
    readonly property real spread: elevation > 0 ? Math.ceil(12 + 44 * elevation) : 0

    ShaderEffect {
        anchors.fill: parent
        anchors.margins: -root.spread
        readonly property real margin: root.spread
        readonly property real elevation: root.elevation
        readonly property real grain: Theme.grain
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property vector2d pad0: Qt.vector2d(0, 0)
        readonly property vector4d radii: root.radii
        readonly property color tint: root.color
        readonly property color line: Theme.alpha(root.border, root.borderOpacity)
        readonly property color shadow: Theme.alpha(Theme.shadow, root.shade)
        fragmentShader: Qt.resolvedUrl("../shaders/sheet.frag.qsb")
    }
}
