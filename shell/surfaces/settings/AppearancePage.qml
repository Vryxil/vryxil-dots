import QtQuick
import QtQuick.Layouts
import qs.core
import qs.design

Page {
    id: root
    title: "Apariencia"
    lead: "Un solo tema para la interfaz, las ventanas, Kitty y Dolphin."
    readonly property var cfg: Config.appearance

    // Un escritorio en miniatura dibujado con la paleta real de cada modo.
    component Desk: Item {
        property var c: ({})
        property real corner: 14
        Rectangle {
            anchors.fill: parent
            color: parent.c.stage ?? "black"
            radius: 7
            bottomRightRadius: parent.corner
        }
        Rectangle { x: 14; y: 26; width: 104; height: 66; radius: 5; bottomRightRadius: 14; color: parent.c.paper ?? "grey"; border.color: parent.c.line ?? "grey" }
        Rectangle { x: 24; y: 38; width: 44; height: 5; radius: 2; color: parent.c.ink ?? "white" }
        Rectangle { x: 24; y: 49; width: 70; height: 3; radius: 1; color: parent.c.ink3 ?? "white" }
        Rectangle { x: 24; y: 56; width: 60; height: 3; radius: 1; color: parent.c.ink3 ?? "white" }
        Rectangle { x: 24; y: 72; width: 26; height: 10; radius: 3; bottomRightRadius: 5; color: parent.c.accent ?? "pink" }
        Rectangle { x: 128; y: 40; width: 54; height: 52; radius: 5; bottomRightRadius: 14; color: parent.c.raised ?? "grey"; border.color: parent.c.line ?? "grey" }
        Rectangle { x: 74; y: 0; width: 48; height: 12; bottomLeftRadius: 10; bottomRightRadius: 10; color: parent.c.paper ?? "grey" }
    }
    component Room: Item {
        id: room
        property string mode
        property string label
        property var tones: ({})
        readonly property bool on: Config.mode === mode
        width: 196
        height: 158
        activeFocusOnTab: true
        Keys.onSpacePressed: pick()
        Keys.onReturnPressed: pick()
        function pick(): void { mode === "wallpaper" ? Config.set("appearance", "mode", mode) : Theme.setMode(mode); }
        Sheet {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 118
            radius: 11
            petal: room.on ? 34 : 18
            color: Theme.raised
            border: room.on ? Theme.accent : Theme.line
            borderOpacity: room.on ? 1 : 0.8
            elevation: room.on ? 0.3 : 0
            Behavior on petal { Move { ms: 420; curve: Motion.swing } }
        }
        Item {
            x: 5; y: 5
            width: parent.width - 10; height: 108
            Desk {
                visible: room.mode !== "wallpaper"
                anchors.fill: parent
                corner: room.on ? 29 : 13
                c: room.tones[room.mode] ?? {}
            }
            // Mitad y mitad: cada lado es un recorte del mismo escritorio.
            Repeater {
                model: room.mode === "wallpaper" ? ["dark", "light"] : []
                Item {
                    id: half
                    required property string modelData
                    required property int index
                    x: index * parent.width / 2
                    width: parent.width / 2
                    height: parent.height
                    clip: true
                    Desk { x: -half.x; width: half.width * 2; height: half.height; corner: room.on ? 29 : 13; c: room.tones[half.modelData] ?? {} }
                }
            }
        }
        T { y: 128; anchors.horizontalCenter: parent.horizontalCenter; role: "serif"; size: 18; font.italic: room.on; text: room.label; color: room.on ? Theme.ink : Theme.ink2 }
        Ring { anchors.bottomMargin: 36; on: room.activeFocus; petal: room.on ? 38 : 22 }
        Tap { onClicked: room.pick() }
    }
    Flow {
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 18
        Room { mode: "dark"; label: "Oscuro"; tones: Theme.raw }
        Room { mode: "light"; label: "Claro"; tones: Theme.raw }
        Room { mode: "wallpaper"; label: "Según el fondo"; tones: Theme.raw }
    }

    Heading { text: "Color" }
    Setting {
        title: "Origen"; note: Config.source === "wallpaper" ? "Cada fondo tiñe todo el escritorio." : "La paleta se mantiene aunque cambies de fondo."
        Choice {
            value: Config.source
            options: [{ value: "wallpaper", label: "Del fondo" }, { value: "preset", label: "Paleta fija" }]
            onPicked: v => Config.set("appearance", "source", v)
        }
    }
    Flow {
        Layout.fillWidth: true
        visible: Config.source === "preset"
        spacing: 10
        Repeater {
            model: Theme.presets
            Item {
                id: preset
                required property var modelData
                readonly property bool on: root.cfg.preset === modelData.id
                readonly property var c: modelData[Theme.mode]
                width: 176; height: 74
                activeFocusOnTab: true
                Keys.onSpacePressed: Config.set("appearance", "preset", modelData.id)
                Keys.onReturnPressed: Config.set("appearance", "preset", modelData.id)
                Sheet { anchors.fill: parent; radius: 10; petal: preset.on ? 34 : 16; color: preset.c.paper; border: preset.on ? preset.c.accent : Theme.line; borderOpacity: 1; Behavior on petal { Move { ms: 420; curve: Motion.swing } } }
                T { x: 14; y: 12; role: "serif"; size: 19; font.italic: preset.on; text: preset.modelData.name; color: preset.c.ink }
                Row {
                    x: 14; y: 46; spacing: -4
                    Repeater {
                        model: [preset.c.accent, preset.c.second, preset.c.bloom]
                        Rectangle { required property var modelData; width: 24; height: 15; radius: 8; bottomRightRadius: 3; color: modelData; border.color: preset.c.paper }
                    }
                }
                Ring { on: preset.activeFocus; petal: preset.on ? 38 : 20 }
                Tap { onClicked: Config.set("appearance", "preset", preset.modelData.id) }
            }
        }
    }
    Setting {
        title: "Acento"; note: "Elige qué color del fondo o de la paleta manda, o escribe el tuyo."
        Row {
            spacing: 8
            Button { text: "Automático"; current: (root.cfg.accent ?? "auto") === "auto"; onClicked: Config.set("appearance", "accent", "auto") }
            Repeater {
                model: Theme.swatches
                Item {
                    id: dot
                    required property var modelData
                    required property int index
                    readonly property bool on: root.cfg.accent === String(index)
                    width: 30; height: 38
                    activeFocusOnTab: true
                    Keys.onSpacePressed: Config.set("appearance", "accent", String(index))
                    Keys.onReturnPressed: Config.set("appearance", "accent", String(index))
                    Sheet {
                        anchors.centerIn: parent
                        width: 26; height: dot.on ? 32 : 24
                        radii: Qt.vector4d(13, 13, 4, 4)
                        color: dot.modelData
                        border: dot.on ? Theme.ink : dot.modelData
                        borderOpacity: 1
                        Behavior on height { Move { ms: 420; curve: Motion.swing } }
                    }
                    Ring { on: dot.activeFocus; anchors.margins: -2; radius: 15; petal: 6 }
                    Tap { onClicked: Config.set("appearance", "accent", String(dot.index)) }
                }
            }
            Field {
                id: hex
                width: 118
                height: 38
                placeholder: "#c98a94"
                text: (root.cfg.accent ?? "").startsWith("#") ? root.cfg.accent : ""
                onAccepted: if (/^#[0-9a-f]{6}$/i.test(text)) Config.set("appearance", "accent", text.toLowerCase()); else shake.restart()
                SequentialAnimation {
                    id: shake
                    Move { target: hex; property: "rotation"; to: 2.5; ms: 70 }
                    Move { target: hex; property: "rotation"; to: -2; ms: 90 }
                    Move { target: hex; property: "rotation"; to: 0; ms: 260; curve: Motion.swing }
                }
            }
        }
    }

    IconPicker {}

    Heading { text: "Movimiento" }
    Setting {
        title: "Animaciones"
        note: ({ full: "Plegados, perspectiva y profundidad.", calm: "Solo transiciones cortas, sin perspectiva ni desplazamientos.", none: "Todo cambia al instante." })[Motion.level]
        Choice {
            value: Motion.level
            options: [{ value: "full", label: "Completas" }, { value: "calm", label: "Serenas" }, { value: "none", label: "Ninguna" }]
            onPicked: v => Config.set("appearance", "motion", v)
        }
    }
    Setting {
        title: "Ventanas de tela"; note: "Se mecen un instante al arrastrarlas."
        Toggle { checked: root.cfg.fabric ?? true; onToggled: v => Config.set("appearance", "fabric", v) }
    }

    Heading { text: "Detalles" }
    Setting { title: "Grano de papel"; Toggle { checked: root.cfg.grain ?? true; onToggled: v => Config.set("appearance", "grain", v) } }
    Setting { title: "Título de la ventana en la barra"; Toggle { checked: root.cfg.windowTitle ?? true; onToggled: v => Config.set("appearance", "windowTitle", v) } }
    Setting { title: "Música en la barra"; Toggle { checked: root.cfg.mediaInBar ?? true; onToggled: v => Config.set("appearance", "mediaInBar", v) } }
    Setting { title: "Reloj de 24 horas"; Toggle { checked: root.cfg.clock24 ?? true; onToggled: v => Config.set("appearance", "clock24", v) } }
    Setting {
        title: "Avisar a las demás aplicaciones"; note: "Navegadores y programas GTK siguen el modo claro u oscuro y el tema de iconos que elijas."
        Toggle { checked: root.cfg.syncApps ?? true; onToggled: v => Config.set("appearance", "syncApps", v) }
    }

    Heading { text: "Dónde se aplica" }
    Repeater {
        model: Object.keys(Theme.report)
        RowLayout {
            id: line
            required property string modelData
            readonly property var row: Theme.report[modelData]
            spacing: 12
            Glyph { name: line.row.ok ? "check" : "warning"; size: 16; color: line.row.ok ? Theme.good : Theme.bad }
            T { role: "label"; text: ({ hyprland: "Hyprland", kitty: "Kitty", kde: "Dolphin y Qt", hyprlock: "Pantalla de bloqueo", gtk: "GTK y navegadores" })[line.modelData] ?? line.modelData; Layout.preferredWidth: 170 }
            T { role: "caption"; text: line.row.detail; wrapMode: Text.WordWrap; Layout.fillWidth: true; Layout.maximumWidth: 480 }
        }
    }
}
