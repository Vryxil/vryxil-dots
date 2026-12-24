// Una imagen encuadrada como fondo de pantalla.
import QtQuick
import qs.core

Image {
    property real drift: 0
    property real density: 1
    width: parent.width * Wallpapers.over
    height: parent.height * Wallpapers.over
    x: (parent.width - width) * (0.5 + drift)
    y: (parent.height - height) / 2
    fillMode: Wallpapers.cover ? Image.PreserveAspectCrop : Image.PreserveAspectFit
    autoTransform: true
    asynchronous: true
    cache: false
    // Nunca se decodifica más de lo que la pantalla puede mostrar.
    sourceSize: Qt.size(Math.ceil(width * density), Math.ceil(height * density))
}
