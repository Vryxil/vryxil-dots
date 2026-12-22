// Tocador (SUPER + A, o el reloj de la barra): calendario, interruptores, sonido, música y avisos.
// Cuelga del arco del reloj y se despliega hacia abajo.
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "control"
    openMs: 680
    closeMs: 260
    onOpenChanged: if (open) Clip.refresh()

    FocusScope {
        id: root
        focus: true
        property int month: 0               // meses respecto al actual
        Keys.onPressed: e => {
            e.accepted = true;
            if (e.key === Qt.Key_PageDown) month++;
            else if (e.key === Qt.Key_PageUp) month--;
            else if (e.key === Qt.Key_Home) month = 0;
            else if (e.key === Qt.Key_Down) Window.activeFocusItem?.nextItemInFocusChain(true)?.forceActiveFocus(Qt.TabFocusReason);
            else if (e.key === Qt.Key_Up) Window.activeFocusItem?.nextItemInFocusChain(false)?.forceActiveFocus(Qt.BacktabFocusReason);
            else e.accepted = false;
        }

        // Puerta en arco: encendida se llena de color.
        component Door: Item {
            id: door
            property string icon
            property string name
            property string state
            property bool on
            property var more: null     // abre los detalles
            signal toggled()
            width: 76
            height: 128
            activeFocusOnTab: true
            Keys.onSpacePressed: toggled()
            Keys.onReturnPressed: toggled()
            Sheet {
                width: 64; height: 78
                anchors.horizontalCenter: parent.horizontalCenter
                radii: Qt.vector4d(32, 32, 6, 6)
                color: Theme.raised
                border: door.activeFocus ? Theme.accent : Theme.line
                borderOpacity: 1
                Item {
                    // El color sube desde el umbral, como una luz que se enciende dentro.
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 78 * fill
                    clip: true
                    property real fill: door.on ? 1 : 0
                    Behavior on fill { Move { ms: 520 } }
                    Sheet { width: 64; height: 78; anchors.bottom: parent.bottom; radii: Qt.vector4d(32, 32, 6, 6); color: Theme.accent; borderOpacity: 0 }
                }
                Glyph {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 5
                    name: door.icon; size: 23
                    color: door.on ? Theme.accentInk : hover.hovered ? Theme.ink : Theme.ink2
                    Behavior on color { Tint {} }
                }
                scale: hover.pressed ? 0.95 : 1
                Behavior on scale { Move { ms: 320; curve: Motion.swing } }
            }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 85; role: "label"; size: 12; text: door.name }
            T { anchors.horizontalCenter: parent.horizontalCenter; y: 102; width: Math.min(implicitWidth, 82); role: "caption"; size: 11; text: door.state }
            Tap { id: hover; onClicked: { door.forceActiveFocus(); door.toggled(); } }
            // El arco enciende y apaga; el nombre lleva a los detalles.
            Rectangle {
                visible: door.more !== null
                anchors.horizontalCenter: parent.horizontalCenter
                y: 119; height: 1; width: under.hovered ? 46 : 14
                color: under.hovered ? Theme.accent : Theme.line
                Behavior on width { Move { ms: 320 } }
                Behavior on color { Tint {} }
            }
            Tap { id: under; visible: door.more !== null; anchors.topMargin: 82; onClicked: door.more() }
        }

        Pleat {
            id: panel
            anchors.horizontalCenter: parent.horizontalCenter
            y: 0
            width: Math.min(doors.visibleChildren.length > 5 ? 900 : 780, root.width - 40)
            height: Math.min(root.height - 80, content.implicitHeight + 104)
            progress: overlay.progress
            folds: 5
            bleed: 56
            Sheet { anchors.fill: parent; anchors.topMargin: -60; elevation: 1; radii: Qt.vector4d(0, 0, 88, 88) }
            MouseArea { anchors.fill: parent }

            RowLayout {
                id: content
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 40; rightMargin: 40; topMargin: 58 }
                spacing: 40

                // ------------------------------------------------ izquierda: tiempo
                ColumnLayout {
                    Layout.preferredWidth: 270
                    Layout.maximumWidth: 270
                    Layout.alignment: Qt.AlignTop
                    spacing: 0
                    T { role: "display"; size: 84; text: Clock.time; Layout.leftMargin: -3 }
                    T { role: "serif"; size: 21; font.italic: true; color: Theme.ink2; text: Clock.day + ", " + Clock.date }
                    RowLayout {
                        Layout.topMargin: 22
                        Layout.fillWidth: true
                        T {
                            role: "label"
                            Layout.fillWidth: true
                            readonly property string raw: Clock.es.toString(grid.first, "MMMM yyyy")
                            text: raw.charAt(0).toUpperCase() + raw.slice(1)
                        }
                        Button { kind: "quiet"; icon: "left"; implicitHeight: 28; onClicked: root.month-- }
                        Button { kind: "quiet"; icon: "right"; implicitHeight: 28; onClicked: root.month++ }
                    }
                    Grid {
                        id: grid
                        Layout.topMargin: 6
                        columns: 7
                        readonly property date first: new Date(Clock.now.getFullYear(), Clock.now.getMonth() + root.month, 1)
                        readonly property int lead: (first.getDay() + 6) % 7
                        readonly property int days: new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
                        Repeater {
                            model: ["l", "m", "x", "j", "v", "s", "d"]
                            T { required property string modelData; width: 38; height: 24; horizontalAlignment: Text.AlignHCenter; role: "caption"; size: 11; text: modelData }
                        }
                        Repeater {
                            model: 42
                            Item {
                                required property int index
                                readonly property int day: index - grid.lead + 1
                                readonly property bool real: day >= 1 && day <= grid.days
                                readonly property bool today: real && root.month === 0 && day === Clock.now.getDate()
                                width: 38
                                height: index >= 35 && grid.lead + grid.days <= 35 ? 0 : 31
                                visible: height > 0
                                Sheet { anchors.centerIn: parent; visible: parent.today; width: 28; height: 30; radii: Qt.vector4d(14, 14, 4, 4); color: Theme.accent; borderOpacity: 0 }
                                T {
                                    anchors.centerIn: parent
                                    visible: parent.real
                                    role: parent.today ? "serif" : "body"
                                    size: parent.today ? 16 : 13
                                    text: parent.day
                                    color: parent.today ? Theme.accentInk : parent.index % 7 > 4 ? Theme.ink3 : Theme.ink2
                                }
                            }
                        }
                    }
                }

                // ------------------------------------------------ derecha: controles
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 14
                    Row {
                        id: doors
                        Layout.fillWidth: true
                        spacing: (parent.width - 76 * visibleChildren.length) / Math.max(1, visibleChildren.length - 1)
                        // Cable y Wi-Fi son dos puertas: cada una enciende y apaga lo suyo.
                        Door {
                            visible: Net.cord !== null || (Net.cords.length > 0 && !Net.hasWifi)
                            icon: on || Net.cord ? "ethernet" : "ethernet-off"; name: "Cable"; on: Net.wired !== null
                            state: Net.wiring ? (on ? "Desconectando…" : "Conectando…") : on ? "Conectado" : Net.cord ? "Desconectado" : "Sin enchufar"
                            onToggled: Net.cord ? Net.toggleCord() : more()
                            more: () => Ui.settings("network", "net")
                        }
                        Door {
                            visible: Net.hasWifi
                            icon: Net.wifiOn ? "wifi" : "wifi-off"; name: "Wi-Fi"; on: Net.wifiOn
                            state: Net.blocked ? "Bloqueado" : !on ? "Apagado" : Net.network?.name ?? "Sin conexión"
                            onToggled: Net.toggle()
                            more: () => Ui.settings("network", "net")
                        }
                        Door {
                            visible: Blue.card
                            icon: Blue.icon; name: "Bluetooth"; on: Blue.on; state: Blue.note
                            onToggled: Blue.toggle()
                            more: () => Ui.settings("network", "bluetooth")
                        }
                        Door { icon: Notifs.quiet ? "bell-off" : "bell"; name: "Silencio"; on: Notifs.quiet; state: on ? "Sin avisos" : "Con avisos"; onToggled: Notifs.quiet = !Notifs.quiet }
                        Door { icon: Theme.dark ? "moon" : "sun"; name: "Tema"; on: Theme.dark; state: Theme.dark ? "Oscuro" : "Claro"; onToggled: Theme.setMode(Theme.dark ? "light" : "dark") }
                        Door { icon: Clip.paused ? "private" : "clipboard"; name: "Privado"; on: Clip.paused; state: on ? "No guarda copias" : "Guarda copias"; onToggled: Clip.pause(!Clip.paused) }
                    }
                    RowLayout {
                        visible: Audio.ready
                        spacing: 14
                        Button { kind: "quiet"; icon: Audio.icon; onClicked: Audio.toggle() }
                        Pleats { Layout.fillWidth: true; count: 30; value: Audio.volume; color: Audio.muted ? Theme.ink3 : Theme.accent; onMoved: v => Audio.set(v) }
                        T { Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight; role: "serif"; size: 18; text: Math.round(Audio.volume * 100) }
                    }
                    RowLayout {
                        visible: Audio.micReady
                        spacing: 14
                        Button { kind: "quiet"; icon: Audio.micIcon; onClicked: Audio.toggleMic() }
                        Pleats { Layout.fillWidth: true; count: 30; value: Audio.micVolume; color: Audio.micMuted ? Theme.ink3 : Theme.accent; onMoved: v => Audio.setMic(v) }
                        T { Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight; role: "serif"; size: 18; text: Math.round(Audio.micVolume * 100) }
                    }
                    RowLayout {
                        visible: Brightness.available
                        spacing: 14
                        Button { kind: "quiet"; icon: "sun"; focusable: false }
                        Pleats { Layout.fillWidth: true; count: 30; step: Brightness.step; value: Brightness.value; onMoved: v => Brightness.set(v) }
                        T { Layout.preferredWidth: 36; horizontalAlignment: Text.AlignRight; role: "serif"; size: 18; text: Math.round(Brightness.value * 100) }
                    }
                    // Música: un resumen; al pulsarla se abre el reproductor.
                    Item {
                        visible: Media.active
                        Layout.fillWidth: true
                        implicitHeight: 84
                        activeFocusOnTab: true
                        Keys.onReturnPressed: Ui.show("player")
                        Keys.onSpacePressed: Media.toggle()
                        Sheet {
                            anchors.fill: parent; color: Theme.raised; radius: 11
                            border: parent.activeFocus ? Theme.accent : Theme.line
                            petal: card.hovered ? 42 : 30
                            Behavior on petal { Move { ms: 320; curve: Motion.swing } }
                        }
                        Tap { id: card; onClicked: Ui.show("player") }
                        Cover { id: art; x: 10; y: 10; width: 64; height: 64; foot: 5; decode: 160; source: Media.art; direction: Media.direction }
                        Column {
                            anchors { left: art.right; right: buttons.left; leftMargin: 14; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            spacing: 3
                            T { width: parent.width; role: "serif"; size: 17; text: Media.title }
                            T { width: parent.width; role: "caption"; text: Media.artist || Media.source }
                        }
                        Row {
                            id: buttons
                            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                            Button { kind: "quiet"; icon: "prev"; enabled: Media.player?.canGoPrevious ?? false; onClicked: Media.previous() }
                            Button { kind: "quiet"; icon: Media.playing ? "pause" : "play"; enabled: Media.player?.canTogglePlaying ?? false; onClicked: Media.toggle() }
                            Button { kind: "quiet"; icon: "next"; enabled: Media.player?.canGoNext ?? false; onClicked: Media.next() }
                        }
                    }
                    // Avisos
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        T { role: "serif"; size: 20; font.italic: true; text: Notifs.history.length ? "Avisos" : "Sin avisos"; color: Notifs.history.length ? Theme.ink : Theme.ink3; Layout.fillWidth: true }
                        Button { visible: Notifs.history.length > 0; kind: "quiet"; text: "Borrar"; implicitHeight: 28; onClicked: Notifs.clear() }
                        Button { kind: "quiet"; icon: "peaks"; implicitHeight: 28; onClicked: Ui.show("performance") }
                        Button { kind: "quiet"; icon: "sliders"; implicitHeight: 28; onClicked: Ui.settings(Ui.section) }
                        Button { kind: "quiet"; icon: "power"; implicitHeight: 28; onClicked: Ui.show("session") }
                    }
                    Scroller {
                        visible: Notifs.history.length > 0
                        Layout.fillWidth: true
                        implicitHeight: Math.min(210, notes.implicitHeight)
                        contentHeight: notes.implicitHeight
                        Column {
                            id: notes
                            width: parent.width - 10
                            spacing: 8
                            Repeater {
                                model: ScriptModel { values: [...Notifs.history].reverse() }
                                NoteCard { required property var modelData; note: modelData; width: notes.width }
                            }
                        }
                    }
                }
            }
        }
    }
}
