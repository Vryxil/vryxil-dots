// Texto. Tres familias con papel fijo: Newsreader habla, Hanken Grotesk explica, DM Mono mide.
import QtQuick
import qs.core

Text {
    id: root
    property string role: "body"        // display | title | serif | body | label | caption | mono
    property real size: ({ display: 56, title: 28, serif: 18, body: 14, label: 13, caption: 12, mono: 12 })[role]
    property int weight: ({ display: 230, title: 300, serif: 370, body: 420, label: 560, caption: 430, mono: 400 })[role]
    readonly property bool isSerif: role === "display" || role === "title" || role === "serif"

    color: role === "caption" || role === "mono" ? Theme.ink3 : Theme.ink
    font.family: isSerif ? Theme.serif : role === "mono" ? Theme.mono : Theme.sans
    font.pixelSize: size
    // En las letras variables el peso va solo en su eje. Repetirlo aquí hace que Qt pierda memoria con cada ventana.
    font.weight: role === "mono" ? weight : Font.Normal
    // Cada valor distinto de un eje es una fuente nueva que se queda en memoria: si el cuerpo se anima, que sean pocos.
    font.variableAxes: isSerif ? ({ wght: weight, opsz: Math.max(6, Math.min(72, Math.round(size) * 0.9)) }) : role === "mono" ? ({}) : ({ wght: weight })
    font.letterSpacing: role === "display" ? -size * 0.022 : role === "title" ? -0.3 : role === "label" ? 0.1 : 0
    font.features: role === "mono" ? ({}) : ({ "tnum": 0, "onum": isSerif ? 1 : 0 })
    lineHeight: isSerif && size > 24 ? 0.98 : 1.15
    textFormat: Text.PlainText
    elide: Text.ElideRight
    renderType: Text.QtRendering
}
