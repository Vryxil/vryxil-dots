// La hoja que se despliega hasta ser el fondo de pantalla. Con t = 0 coincide con la hoja de la galería y con t = 1, píxel a
// píxel, con lo que dibuja el fondo: se puede cambiar una por otro sin que se note.
import QtQuick
import qs.core

ShaderEffect {
    id: root
    property real t: 0
    property var source
    property rect from: Qt.rect(0, 0, 1, 1)         // la hoja, en píxeles de pantalla
    property vector4d corners: Qt.vector4d(0, 0, 0, 0)
    property real aspect: 1.6                       // ancho / alto de la imagen
    property real drift: 0
    property vector4d cropFrom: Qt.vector4d(1, 1, 0, 0)

    readonly property real panels: 2 * Math.max(3, Math.min(8, Math.round(width / 350))) + 1
    readonly property real brim: 0.14
    readonly property vector2d view: Qt.vector2d(width, height)
    readonly property vector4d rest: Qt.vector4d(from.x, from.y, from.width, from.height)
    readonly property vector4d radii: corners.times(width / Math.max(1, from.width))
    readonly property vector4d cropTo: {
        const a = width / Math.max(1, height), wide = a > aspect;
        if (!Wallpapers.cover)
            return wide ? Qt.vector4d(a / aspect, 1, 0, 0) : Qt.vector4d(1, aspect / a, 0, 0);
        const x = (wide ? 1 : a / aspect) / Wallpapers.over, y = (wide ? aspect / a : 1) / Wallpapers.over;
        return Qt.vector4d(x, y, x * (Wallpapers.over - 1) * drift, 0);
    }
    readonly property color ground: Theme.ground
    readonly property real strength: Theme.dark ? 1 : 0.8

    mesh: GridMesh { resolution: Qt.size(root.panels + 2, 1) }
    vertexShader: Qt.resolvedUrl("../shaders/cloth.vert.qsb")
    fragmentShader: Qt.resolvedUrl("../shaders/cloth.frag.qsb")
}
