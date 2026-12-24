// Imagen recortada con la forma de la casa (arco, pétalo) sin capas intermedias.
import QtQuick
import qs.core

Item {
    id: root
    property alias source: image.source
    property alias status: image.status
    property vector4d radii: Qt.vector4d(10, 10, 24, 10)
    property int decode: 640
    readonly property bool ready: image.status === Image.Ready
    readonly property real ratio: image.implicitHeight > 0 ? image.implicitWidth / image.implicitHeight : 1
    Image {
        id: image
        visible: false
        asynchronous: true
        sourceSize.width: root.decode
        mipmap: true
    }
    ShaderEffect {
        anchors.fill: parent
        // Mientras la imagen llega se dibuja sin que se vea: así el sombreador ya está preparado y no da un tirón a mitad del gesto.
        visible: root.ready || image.status === Image.Loading
        property var source: image
        readonly property real aspect: root.ratio
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property vector4d radii: root.radii
        fragmentShader: Qt.resolvedUrl("../shaders/mask.frag.qsb")
        opacity: root.ready ? 1 : 0.004
        Behavior on opacity { NumberAnimation { duration: Motion.d(260) } }
    }
}
