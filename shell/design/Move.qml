// Animación numérica con las curvas de la casa: Behavior on x { Move { curve: Motion.swing } }
import QtQuick
import qs.core

NumberAnimation {
    property var curve: Motion.unfold
    property int ms: 420
    duration: Motion.d(ms)
    easing.type: Easing.BezierSpline
    easing.bezierCurve: curve
}
