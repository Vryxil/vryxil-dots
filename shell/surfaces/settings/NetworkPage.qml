// Redes y Bluetooth. Cada pestaña enciende su búsqueda al abrirse y la apaga al salir.
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.design

Page {
    id: root
    title: "Conectividad"
    lead: "Redes, Bluetooth y todo lo que conecta tu equipo con lo demás."
    property string part: Ui.part || "net"
    Connections { target: Ui; function onPartChanged(): void { if (Ui.part) root.part = Ui.part; } }
    Component.onCompleted: Link.scan()
    // Las radios también cambian desde fuera: con una tecla del equipo o desde el tocador.
    Connections { target: Net; function onWifiOnChanged(): void { look.restart(); } }
    Connections { target: Blue; function onOnChanged(): void { look.restart(); } }
    Timer { id: look; interval: 500; onTriggered: Link.scan() }

    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        Layout.topMargin: 4
        Choice {
            value: root.part
            options: [{ value: "net", label: "Redes", icon: "wifi" }, { value: "bluetooth", label: "Bluetooth", icon: "bluetooth" }]
            onPicked: v => root.part = v
        }
        Item { Layout.fillWidth: true }
        Glyph { name: "plane"; size: 17; color: Link.airplane ? Theme.accent : Theme.ink3 }
        T { role: "label"; text: "Modo avión"; color: Link.airplane ? Theme.ink : Theme.ink2 }
        Toggle { checked: Link.airplane; enabled: !Link.busy && Link.data !== null; onToggled: v => Link.setAirplane(v) }
    }
    T {
        visible: Link.failure !== ""
        role: "caption"; color: Theme.bad; text: Link.failure
        wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.leftMargin: 4
    }
    Loader {
        id: tab
        Layout.fillWidth: true
        Layout.leftMargin: 4
        sourceComponent: root.part === "bluetooth" ? blue : net
        // Cada pestaña entra desde su lado.
        property real arrival: 1
        onLoaded: enter.restart()
        Move on arrival { id: enter; running: false; from: 0; to: 1; ms: 460 }
        opacity: arrival
        transform: Translate { x: (1 - tab.arrival) * (root.part === "bluetooth" ? 36 : -36) }
    }
    Component { id: net; NetworkTab { page: root } }
    Component { id: blue; BluetoothTab { page: root } }
}
