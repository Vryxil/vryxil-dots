// Desplazamiento del touchpad: dos dedos o el borde, natural o tradicional.
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.design

ColumnLayout {
    id: root
    spacing: 16
    readonly property string locked: "Lo fija tu user.lua, y manda sobre esto."
    Component.onCompleted: Touch.scan()

    PadSketch { edge: Touch.edge; natural: Touch.natural; Layout.topMargin: 6; Layout.bottomMargin: 6 }
    Setting {
        title: "Desplazarse con"
        note: Touch.pinned.includes("scroll") ? root.locked
            : Touch.edge ? "Un dedo por el borde derecho o, hacia los lados, por el inferior."
            : "Dos dedos en cualquier parte del touchpad."
        Choice {
            enabled: !Touch.pinned.includes("scroll")
            opacity: enabled ? 1 : 0.5
            value: Touch.edge ? "edge" : "fingers"
            options: [{ value: "fingers", label: "Dos dedos" }, { value: "edge", label: "El borde" }]
            onPicked: v => Touch.choose("scroll", v)
        }
    }
    Setting {
        title: "Desplazamiento natural"
        note: Touch.pinned.includes("natural") ? root.locked
            : Touch.natural ? "El contenido sigue a tus dedos, como en un móvil."
            : "Subir los dedos sube por la página, como con la rueda del ratón."
        Toggle {
            enabled: !Touch.pinned.includes("natural")
            checked: Touch.natural
            onToggled: v => Touch.choose("natural", v)
        }
    }
    T {
        role: "caption"
        color: Touch.failure ? Theme.bad : Theme.ink3
        text: Touch.failure || "Es una forma o la otra: con el borde, dos dedos dejan de desplazar."
            + (Touch.present ? "" : "\nAhora no aparece ningún touchpad. Lo que elijas valdrá en cuanto haya uno.")
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }
}
