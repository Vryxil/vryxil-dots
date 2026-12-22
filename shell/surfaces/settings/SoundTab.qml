// Salidas o micrófonos: arriba el que se usa, con su nivel; debajo, todos los que hay.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import qs.core
import qs.design

ColumnLayout {
    id: root
    property bool out: true
    property var page
    property string unfolded: ""
    spacing: 10
    readonly property var nodes: out ? Sound.sinks : Sound.sources
    readonly property var node: out ? Audio.sink : Audio.mic
    readonly property bool ready: out ? Audio.ready : Audio.micReady
    readonly property bool off: out ? Audio.silent : Audio.micSilent
    readonly property real level: out ? Audio.volume : Audio.micVolume

    T {
        visible: !root.ready
        Layout.fillWidth: true; wrapMode: Text.WordWrap
        role: "body"; color: Theme.ink2
        text: !Pipewire.ready ? "PipeWire no está en marcha, y sin él no se puede ajustar el sonido. Instálalo con: sudo pacman -S pipewire-audio pipewire-pulse" : root.out ? "No hay ninguna salida de sonido." : "No hay ningún micrófono conectado."
    }
    Item {
        visible: root.ready
        Layout.fillWidth: true
        implicitHeight: board.implicitHeight + 38
        Sheet { anchors.fill: parent; radius: 12; petal: 44; color: Theme.raised }
        ColumnLayout {
            id: board
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 24; rightMargin: 24 }
            spacing: 12
            RowLayout {
                spacing: 14
                Glyph { name: Sound.icon(root.node); size: 24; color: Theme.accent }
                Flip { Layout.fillWidth: true; role: "serif"; size: 23; weight: 370; maxWidth: board.width - 60; text: Sound.name(root.node) }
            }
            RowLayout {
                spacing: 14
                Button { kind: "quiet"; icon: root.out ? Audio.icon : Audio.micIcon; onClicked: root.out ? Audio.toggle() : Audio.toggleMic() }
                Pleats { shy: true; Layout.fillWidth: true; implicitHeight: 32; count: 44; step: 0.02; value: root.level; color: root.off ? Theme.ink3 : Theme.accent; onMoved: v => root.out ? Audio.set(v) : Audio.setMic(v) }
                T { Layout.preferredWidth: 46; horizontalAlignment: Text.AlignRight; role: "serif"; size: 25; text: Math.round(root.level * 100) }
            }
            // Salida: cuánto va a cada lado, y probarlo.
            Balance {
                visible: root.out && Audio.sided(Audio.sink?.audio)
                Layout.fillWidth: true
                Layout.topMargin: 6
                value: Audio.balance(Audio.sink?.audio)
                level: root.off ? 0 : root.level
                testing: Sound.testing
                onMoved: v => Audio.setBalance(Audio.sink.audio, v)
                onTested: side => Sound.test(side, Audio.sink)
            }
            RowLayout {
                visible: root.out && !Audio.sided(Audio.sink?.audio)
                Button { icon: "volume"; text: "Probar"; onClicked: Sound.test("both", Audio.sink) }
            }
            // Entrada: lo que oye ahora mismo. Solo escucha mientras esta pestaña está a la vista.
            RowLayout {
                visible: !root.out
                spacing: 14
                Item {
                    Layout.preferredWidth: 35; Layout.preferredHeight: 26
                    T { anchors.centerIn: parent; role: "caption"; text: "oye" }
                }
                Item {
                    id: meter
                    Layout.fillWidth: true; implicitHeight: 26
                    property real heard: 0
                    // Sube de golpe y cae despacio, como una aguja.
                    Behavior on heard { NumberAnimation { duration: Motion.level === "none" ? 0 : 110; easing.type: Easing.OutQuad } }
                    PwNodePeakMonitor {
                        id: ear
                        node: root.out ? null : Audio.mic
                        enabled: !root.out && Audio.micReady && !Sound.echo
                        // De 50 dB de silencio a voz plena; en lineal, la voz apenas movería la aguja.
                        onPeakChanged: { const v = root.off ? 0 : Math.max(0, Math.min(1, 1 + Math.log10(Math.max(1e-5, peak * Math.pow(root.level, 3))) * 20 / 50)); meter.heard = Math.max(v, meter.heard - 0.09); }
                        onEnabledChanged: if (!enabled) meter.heard = 0
                    }
                    Row {
                        anchors.fill: parent
                        Repeater {
                            model: 44
                            Item {
                                id: bar
                                required property int index
                                readonly property real on: Math.max(0, Math.min(1, meter.heard * 44 - index))
                                width: meter.width / 44; height: meter.height
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 2 + (bar.width - 5) * bar.on
                                    height: parent.height * (0.3 + 0.6 * bar.on)
                                    radius: Math.min(width, 3)
                                    color: bar.on > 0.02 ? (bar.index > 40 ? Theme.warn : bar.index % 2 ? Theme.second : Theme.mix(Theme.second, Theme.raised, 0.25)) : Theme.line
                                }
                            }
                        }
                    }
                }
                Button {
                    icon: Sound.echo ? (Sound.echo === "oyendo" ? "volume" : "mic") : "play"
                    text: Sound.echo === "grabando" ? "Habla…" : Sound.echo === "oyendo" ? "Así te oyen" : "Grabar y oírme"
                    current: Sound.echo !== ""
                    onClicked: Sound.listen(Audio.mic)
                }
            }
            T { visible: !root.out && root.off; role: "caption"; color: Theme.warn; text: "Está silenciado: nadie te oye." }
        }
    }

    Heading { visible: root.nodes.length > 0; text: root.out ? "Por dónde suena" : "Con qué te oyen" }
    Repeater {
        model: ScriptModel { values: root.nodes }
        AudioRow {
            required property var modelData
            node: modelData
            used: modelData === root.node
            open: root.unfolded === modelData.name
            onUnfold: root.unfolded = open ? "" : modelData.name
            onSettled: root.page.reveal(this)
        }
    }
    Repeater {
        model: ScriptModel { values: Sound.asleep(root.nodes); objectProp: "id" }
        AudioRow {
            required property var modelData
            card: modelData
            open: root.unfolded === "card" + modelData.id
            onUnfold: root.unfolded = open ? "" : "card" + modelData.id
            onSettled: root.page.reveal(this)
        }
    }
}
