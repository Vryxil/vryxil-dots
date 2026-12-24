// Atajos del teclado y desplazamiento del touchpad.
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.design

Page {
    id: root
    title: "Atajos y touchpad"
    lead: part === "touchpad" ? "Con qué gesto te desplazas y hacia dónde va el contenido." : "Los que están activos ahora. Se cambian en ~/.config/hypr/user.lua."
    property string part: Ui.part || "keys"
    Connections { target: Ui; function onPartChanged(): void { if (Ui.part) root.part = Ui.part; } }

    Choice {
        Layout.leftMargin: 4
        Layout.topMargin: 4
        value: root.part
        options: [{ value: "keys", label: "Atajos", icon: "keyboard" }, { value: "touchpad", label: "Touchpad", icon: "touchpad" }]
        onPicked: v => root.part = v
    }
    Loader {
        id: tab
        Layout.fillWidth: true
        Layout.leftMargin: 4
        sourceComponent: root.part === "touchpad" ? touchpad : keys
        // Cada pestaña entra desde su lado.
        property real arrival: 1
        onLoaded: enter.restart()
        Move on arrival { id: enter; running: false; from: 0; to: 1; ms: 460 }
        opacity: arrival
        transform: Translate { x: (1 - tab.arrival) * (root.part === "touchpad" ? 36 : -36) }
    }
    Component { id: keys; KeysTab {} }
    Component { id: touchpad; TouchpadTab {} }
}
