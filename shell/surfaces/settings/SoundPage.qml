// Sonido: por dónde sale, por dónde entra, cuánto se oye cada aplicación y cómo suenan los avisos.
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.design

Page {
    id: root
    title: "Sonido"
    lead: "Por dónde suena, con qué te oyen y cuánto se oye cada cosa."
    readonly property var parts: ["out", "in", "apps", "alerts"]
    property string part: parts.includes(Ui.part) ? Ui.part : "out"
    Connections { target: Ui; function onPartChanged(): void { if (root.parts.includes(Ui.part)) root.part = Ui.part; } }
    Component.onCompleted: Sound.watching = true
    Component.onDestruction: Sound.watching = false

    Choice {
        Layout.leftMargin: 4
        Layout.topMargin: 4
        value: root.part
        options: [{ value: "out", label: "Salida", icon: "volume" }, { value: "in", label: "Micrófono", icon: "mic" }, { value: "apps", label: "Aplicaciones", icon: "apps" }, { value: "alerts", label: "Avisos", icon: "bell" }]
        onPicked: v => { tab.way = root.parts.indexOf(v) > root.parts.indexOf(root.part) ? 1 : -1; root.part = v; }
    }
    T {
        visible: Sound.failure !== ""
        role: "caption"; color: Theme.bad; text: Sound.failure
        wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.leftMargin: 4
    }
    Loader {
        id: tab
        Layout.fillWidth: true
        Layout.leftMargin: 4
        sourceComponent: ({ out: sinks, in: sources, apps: streams, alerts: alerts })[root.part]
        property int way: 1
        property real arrival: 1
        onLoaded: enter.restart()
        Move on arrival { id: enter; running: false; from: 0; to: 1; ms: 460 }
        opacity: arrival
        transform: Translate { x: (1 - tab.arrival) * 36 * tab.way }
    }
    Component { id: sinks; SoundTab { page: root } }
    Component { id: sources; SoundTab { page: root; out: false } }
    Component { id: streams; StreamsTab { page: root } }
    Component { id: alerts; AlertsTab {} }
}
