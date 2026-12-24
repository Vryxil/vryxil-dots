// Reproductor (SUPER + R, o la música en la barra). Un arco con la portada dentro; su borde es
// un abanico plisado que mide la canción. Maneja lo que ya esté sonando en cualquier aplicación.
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "player"
    openMs: 1050
    closeMs: 540
    onAliveChanged: Media.watchers += alive ? 1 : -1

    FocusScope {
        id: root
        focus: true
        // Reparto del gesto: se abre el abanico, sube el arco, aparece la portada y cae la hoja.
        function phase(from: real, to: real): real {
            const t = Math.max(0, Math.min(1, (overlay.progress - from) / (to - from)));
            return overlay.open ? 1 - Math.pow(1 - t, 4) : t * t;
        }
        readonly property real k: Math.min(1, (height - 108) / (panel.outer + sheet.height), (width - 40) / 620)
        // Con algo sonando el papel está tenso; en pausa, el abanico se recoge.
        property real life: Media.playing ? 1 : 0
        Behavior on life { Move { ms: 760 } }

        Keys.onPressed: e => {
            const shift = e.modifiers & Qt.ShiftModifier;
            e.accepted = true;
            switch (e.key) {
            case Qt.Key_Space: case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_K: if (!e.isAutoRepeat) Media.toggle(); break;
            case Qt.Key_Left: shift ? Media.previous() : Media.seekTo(Media.position - 5); break;
            case Qt.Key_Right: shift ? Media.next() : Media.seekTo(Media.position + 5); break;
            case Qt.Key_P: Media.previous(); break;
            case Qt.Key_N: Media.next(); break;
            case Qt.Key_Home: Media.seekTo(0); break;
            case Qt.Key_Up: Audio.set(Audio.volume + 0.05); break;
            case Qt.Key_Down: Audio.set(Audio.volume - 0.05); break;
            case Qt.Key_M: Audio.toggle(); break;
            case Qt.Key_S: Media.shuffle(); break;
            case Qt.Key_R: Media.loop(); break;
            case Qt.Key_PageDown: Media.step(1); break;
            case Qt.Key_PageUp: Media.step(-1); break;
            case Qt.Key_0: case Qt.Key_A: Media.pick(null); break;
            default:
                if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9 && Media.players[e.key - Qt.Key_1]) Media.pick(Media.players[e.key - Qt.Key_1]);
                else e.accepted = false;
            }
        }

        Item {
            id: panel
            readonly property real outer: 310
            readonly property real inner: 226
            width: outer * 2
            height: outer + sheet.height
            anchors.horizontalCenter: parent.horizontalCenter
            y: (root.height - height * root.k) * 0.46
            scale: root.k
            transformOrigin: Item.Top
            MouseArea { anchors.fill: parent; readonly property Steps wheel: Steps {}; onWheel: e => Audio.nudge(wheel.take(e)) }

            // ------------------------------------------------ hoja
            Pleat {
                id: sheet
                y: panel.outer
                width: parent.width
                height: body.implicitHeight + 122 + 24
                // El tiempo tal cual: los pliegues ya frenan solos.
                progress: Math.max(0, Math.min(1, overlay.open ? (overlay.progress - 0.26) / 0.5 : (overlay.progress - 0.3) / 0.7))
                folds: 4
                stagger: 1.1
                bleed: 56
                Sheet { anchors.fill: parent; elevation: 1; radii: Qt.vector4d(3, 3, 64, 16) }

                // El tiempo se lee al pie de cada lado del abanico.
                Item {
                    visible: Media.active
                    y: 13
                    width: parent.width
                    T {
                        id: elapsed
                        x: (panel.outer - panel.inner - width) / 2
                        role: "mono"; size: 13
                        readonly property bool aiming: fan.pointed >= 0 && Media.seekable
                        color: aiming ? Theme.accent : Theme.ink2
                        text: Media.clock(aiming ? fan.pointed * Media.length : Media.position)
                    }
                    T {
                        x: parent.width - (panel.outer - panel.inner + width) / 2
                        role: "mono"; size: 13
                        text: Media.length > 0 ? Media.clock(Media.length) : "directo"
                    }
                }

                ColumnLayout {
                    id: body
                    anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: 122; leftMargin: 28; rightMargin: 28 }
                    spacing: 0
                    Flip {
                        Layout.alignment: Qt.AlignHCenter
                        text: Media.active ? Media.title : "Nada sonando"
                        role: "display"; size: text.length > 32 ? 31 : 40; weight: 260
                        maxWidth: 540
                    }
                    Flip {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 3
                        role: "serif"; size: 19; weight: 370; italic: true
                        delay: 70
                        maxWidth: 520
                        color: Theme.ink2
                        text: !Media.active ? "Pon música o un vídeo en cualquier aplicación" : [Media.artist, Media.album].filter(s => s).join(", ") || Media.source
                    }

                    // Mandos
                    Row {
                        visible: Media.active
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 20
                        spacing: 14
                        // Un mando discreto: encendido, se tiñe y deja un punto debajo.
                        component Control: Item {
                            id: control
                            property string icon
                            property bool lit: false
                            signal clicked()
                            width: 44; height: 44
                            anchors.verticalCenter: parent.verticalCenter
                            activeFocusOnTab: enabled
                            opacity: enabled ? 1 : 0.35
                            Keys.onReturnPressed: clicked()
                            Keys.onSpacePressed: clicked()
                            scale: over.pressed ? 0.92 : 1
                            Behavior on scale { Move { ms: 240; curve: Motion.swing } }
                            Sheet { anchors.fill: parent; visible: over.hovered && control.enabled || control.activeFocus; color: Theme.raised; border: control.activeFocus ? Theme.accent : Theme.line; radius: 10; petal: 20 }
                            Glyph { anchors.centerIn: parent; name: control.icon; size: 20; color: control.lit ? Theme.accent : over.hovered ? Theme.ink : Theme.ink2; Behavior on color { Tint {} } }
                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 37; width: control.lit ? 5 : 0; height: width; radius: 3; color: Theme.accent; Behavior on width { Move { ms: 320; curve: Motion.swing } } }
                            Tap { id: over; onClicked: control.clicked() }
                        }
                        Control { icon: "shuffle"; enabled: Media.player?.shuffleSupported ?? false; lit: Media.shuffled; onClicked: Media.shuffle() }
                        Control { icon: "prev"; enabled: Media.player?.canGoPrevious ?? false; onClicked: Media.previous() }
                        Item {
                            // La puerta: encendida, el color sube desde el umbral.
                            id: door
                            width: 64; height: 72
                            activeFocusOnTab: true
                            Keys.onReturnPressed: Media.toggle()
                            Keys.onSpacePressed: Media.toggle()
                            scale: press.pressed ? 0.95 : 1
                            Behavior on scale { Move { ms: 320; curve: Motion.swing } }
                            readonly property vector4d arch: Qt.vector4d(32, 32, 7, 7)
                            Sheet { anchors.fill: parent; radii: door.arch; color: press.hovered ? Theme.raised : Theme.paper; border: Theme.accent; borderOpacity: press.hovered || door.activeFocus ? 1 : 0.6 }
                            Item {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: parent.height * root.life
                                clip: true
                                Sheet { width: door.width; height: door.height; anchors.bottom: parent.bottom; radii: door.arch; color: Theme.accent; borderOpacity: 0 }
                            }
                            Glyph {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 4
                                name: Media.playing ? "pause" : "play"; size: 25; filled: !Media.playing
                                color: root.life > 0.5 ? Theme.accentInk : Theme.accent
                                Behavior on color { Tint {} }
                            }
                            Ring { radius: 36; petal: 12; bottomLeftRadius: 12 }
                            Tap { id: press; onClicked: Media.toggle() }
                        }
                        Control { icon: "next"; enabled: Media.player?.canGoNext ?? false; onClicked: Media.next() }
                        Control {
                            icon: "repeat"; enabled: Media.player?.loopSupported ?? false; lit: Media.looping; onClicked: Media.loop()
                            T { visible: Media.loopingOne; anchors { right: parent.right; top: parent.top; rightMargin: 6; topMargin: 4 } role: "caption"; size: 10; weight: 700; text: "1"; color: Theme.accent }
                        }
                    }

                    // Con qué fuente se trabaja: lo que suene, o una fija.
                    SourcePicker { visible: Media.active; Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 20; room: 564 }
                    // Cómo cambiar de fuente, y por dónde sale todo ello.
                    Row {
                        visible: Media.active || Audio.ready
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 14
                        spacing: 20
                        Kbd { visible: Media.players.length > 1; anchors.verticalCenter: parent.verticalCenter; keys: "AvPág"; does: "Otra fuente" }
                        Item {
                            id: way
                            visible: Audio.ready
                            anchors.verticalCenter: parent.verticalCenter
                            width: said.width; height: said.height
                            activeFocusOnTab: true
                            Keys.onReturnPressed: Ui.settings("sound", "out")
                            Keys.onSpacePressed: Ui.settings("sound", "out")
                            readonly property bool hot: out.hovered || activeFocus
                            Row {
                                id: said
                                spacing: 8
                                Glyph { anchors.verticalCenter: parent.verticalCenter; name: Audio.silent ? "mute" : Sound.icon(Audio.sink); size: 15; color: way.hot ? Theme.ink2 : Theme.ink3 }
                                T { anchors.verticalCenter: parent.verticalCenter; role: "caption"; width: Math.min(implicitWidth, 300); text: `Suena por ${Sound.name(Audio.sink)}`; color: way.hot ? Theme.ink : Theme.ink3; Behavior on color { Tint {} } }
                                Glyph { anchors.verticalCenter: parent.verticalCenter; name: "right"; size: 10; color: Theme.ink3 }
                            }
                            Ring { on: way.activeFocus; petal: 12 }
                            Tap { id: out; anchors.margins: -6; onClicked: Ui.settings("sound", "out") }
                        }
                    }

                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 18
                        spacing: 13
                        Kbd { visible: Media.seekable; keys: "← →"; does: "Mover" }
                        Kbd { visible: (Media.player?.canGoNext || Media.player?.canGoPrevious) ?? false; keys: "⇧ ← →"; does: "Canción" }
                        Kbd { visible: Media.active; keys: "Espacio"; does: Media.playing ? "Pausar" : "Seguir" }
                        Kbd { keys: "↑ ↓"; does: "Volumen" }
                        Kbd { keys: "Esc"; does: "Cerrar" }
                    }
                }
            }

            // ------------------------------------------------ arco
            Item {
                // El fondo del arco sube desde la hoja, como un sol.
                x: panel.outer - panel.inner - 24
                width: (panel.inner + 24) * 2
                height: panel.outer
                clip: true
                visible: overlay.progress > 0.05
                Sheet {
                    width: parent.width
                    height: width
                    y: panel.outer - (panel.inner + 24) * root.phase(0.1, 0.6)
                    radii: Qt.vector4d(width / 2, width / 2, width / 2, width / 2)
                    borderOpacity: 0
                }
            }
            Fan {
                id: fan
                width: parent.width
                height: panel.outer
                outer: panel.outer
                inner: panel.inner
                open: overlay.open ? root.phase(0, 0.66) : Math.min(1, overlay.progress / 0.7)
                slack: 0.75 * (1 - root.life)
                value: Media.progress
                on: Theme.mix(Theme.mix(Theme.accent, Theme.bloom, 0.35), Theme.accent, root.life)
                interactive: Media.seekable
                onMoved: v => Media.seekTo(v * Media.length)
            }
            Cover {
                id: cover
                readonly property real rise: root.phase(0.32, 0.9)
                width: (panel.inner - 18) * 2
                height: width / 2 + 94
                x: panel.outer - width / 2
                y: panel.outer - width / 2
                source: Media.art
                direction: Media.direction
                decode: 900
                opacity: Math.min(1, rise * 1.6)
                scale: (0.86 + 0.14 * rise) * (0.975 + 0.025 * root.life)
                transformOrigin: Item.Bottom
            }
        }
    }
}
