// La barra: tres etiquetas de papel colgadas del canto superior, y una cuarta cuando hay música.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Wayland
import qs.core
import qs.design

Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        color: "transparent"
        anchors { top: true; left: true; right: true }
        implicitHeight: 104                 // incluye la sombra; solo se reserva `reserve`
        exclusiveZone: 38
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "plisse-bar"
        // Solo responden los papeles, no el hueco entre ellos. Se dan medidas y no `item`: Quickshell mide el elemento
        // con su desplazamiento, y durante la entrada está fuera de la pantalla; la barra se quedaba sin clics.
        component Zone: Region { property Item of; x: of.x; width: of.visible ? of.width : 0; height: of.visible ? of.height : 0 }
        mask: Region {
            Zone { of: left }
            Zone { of: post }
            Zone { of: centre }
            Zone { of: tune }
            Zone { of: right }
        }

        readonly property var monitor: Hyprland.monitorFor(screen)
        readonly property var toplevel: Hyprland.activeToplevel
        readonly property bool titled: (Config.appearance.windowTitle ?? true) && toplevel !== null && toplevel?.monitor === monitor

        // Las etiquetas caen una tras otra al aparecer.
        property real drop: 0
        Component.onCompleted: drop = 1
        Behavior on drop { NumberAnimation { duration: Motion.d(1100) } }
        function fall(i: int): real {
            const t = Math.max(0, Math.min(1, drop * 1.5 - i * 0.22));
            return Motion.none ? 1 : 1 - Math.pow(1 - t, 4);
        }

        // ---------------------------------------------------------- escritorios y ventana
        Item {
            id: left
            x: 14
            height: 34
            width: row.width + 28
            transform: Translate { y: -60 * (1 - win.fall(0)) }
            Behavior on width { Move { ms: 460 } }
            Sheet {
                anchors.fill: parent
                anchors.topMargin: -14
                elevation: 0.34
                radii: Qt.vector4d(0, 0, 20, 7)
            }
            Row {
                id: row
                x: 14
                height: parent.height
                spacing: 12
                Row {
                    id: strip
                    height: parent.height
                    spacing: 3
                    readonly property int active: win.monitor?.activeWorkspace?.id ?? 1
                    readonly property var used: Hyprland.workspaces.values.filter(w => w.id > 0).map(w => w.id)
                    readonly property int last: Math.max(5, active, ...used)
                    Repeater {
                        model: Math.min(10, strip.last)
                        Item {
                            id: leaf
                            required property int index
                            readonly property int number: index + 1
                            readonly property bool on: strip.active === number
                            readonly property bool busy: strip.used.includes(number)
                            readonly property bool urgent: Hyprland.workspaces.values.find(w => w.id === number)?.urgent ?? false
                            width: on ? 30 : 9
                            height: strip.height
                            Behavior on width { Move { ms: 520; curve: Motion.swing } }
                            Rectangle {
                                anchors.centerIn: parent
                                width: leaf.on ? parent.width : tap.hovered ? 7 : 5
                                height: leaf.on ? 20 : tap.hovered ? 18 : leaf.busy ? 14 : 7
                                radius: leaf.on ? 6 : 2
                                bottomRightRadius: leaf.on ? 11 : 2
                                color: leaf.on ? Theme.accent : leaf.urgent ? Theme.bad : leaf.busy ? Theme.ink3 : Theme.line
                                Behavior on height { Move { ms: 320; curve: Motion.swing } }
                                Behavior on width { Move { ms: 320 } }
                                Behavior on color { Tint {} }
                            }
                            T {
                                anchors.centerIn: parent
                                role: "serif"
                                size: 15
                                weight: 480
                                font.italic: true
                                text: leaf.number
                                color: Theme.accentInk
                                opacity: leaf.on ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Motion.d(240) } }
                            }
                            Tap { id: tap; onClicked: win.go(leaf.number) }
                        }
                    }
                }
                T {
                    id: title
                    visible: text !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    role: "serif"
                    size: 15
                    font.italic: true
                    color: Theme.ink2
                    // Hay programas que cambian su título varias veces por segundo (un girador, un porcentaje). Al pasar a otra
                    // ventana se ve al momento; los de la misma, como mucho dos por segundo, y mientras no paren la etiqueta no
                    // encoge: con cada letra de más o de menos volvería a animarse y la barra no descansaría nunca.
                    readonly property string latest: win.titled ? win.toplevel?.title ?? "" : ""
                    property var of: null
                    property real least: 0
                    function take(): void {
                        least = calm.running && of === win.toplevel ? Math.max(least, implicitWidth) : 0;
                        of = win.toplevel;
                        text = latest;
                        pace.restart();
                        calm.restart();
                    }
                    onLatestChanged: if (!pace.running || of !== win.toplevel) take()
                    Timer { id: pace; interval: 500; onTriggered: if (title.text !== title.latest) title.take() }
                    Timer { id: calm; interval: 2500; onTriggered: title.least = 0 }
                    width: Math.max(0, Math.min(Math.max(implicitWidth, least), win.width * 0.22, (post.wanted ? centre.x - 220 : centre.x - 40) - left.x - strip.width - 40))
                }
            }
            WheelHandler {
                readonly property Steps steps: Steps { travel: 36; level: false }
                acceptedDevices: PointerDevice.AllDevices
                onWheel: e => { const n = steps.take(e); if (n) win.go(Math.max(1, strip.active - n)); }
            }
        }
        function go(n: int): void {
            Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = ${n} })` : `workspace ${n}`);
        }

        // ---------------------------------------------------------- reloj
        Item {
            id: centre
            anchors.horizontalCenter: parent.horizontalCenter
            width: 148
            height: (clockTap.hovered || Ui.open === "control" ? 48 : 40)
            transform: Translate { y: -70 * (1 - win.fall(1)) }
            Behavior on height { Move { ms: 380; curve: Motion.swing } }
            Sheet {
                anchors.fill: parent
                anchors.topMargin: -30
                elevation: 0.34
                // Arco invertido: el motivo de la casa, colgado del techo.
                radii: Qt.vector4d(0, 0, 38, 38)
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 5 + (centre.height - 40) * 0.5
                spacing: 9
                T { role: "serif"; size: 21; weight: 380; text: Clock.time; font.letterSpacing: -0.3 }
                T {
                    role: "caption"
                    size: 11
                    text: Clock.brief.replace(".", "")
                    anchors.baseline: parent.children[0].baseline
                }
            }
            Tap { id: clockTap; onClicked: Ui.toggle("control") }
        }

        // ---------------------------------------------------------- avisos sin leer
        Item {
            id: post
            // Solo aparece si hay algo por leer, o para recordar que los avisos están callados.
            readonly property bool wanted: Notifs.unread > 0 || Notifs.quiet
            readonly property bool unfolded: postTap.hovered && Notifs.unread > 0
            readonly property var names: [...new Set(Notifs.history.filter(n => Notifs.fresh(n)).reverse().map(n => n.appName || "Aviso"))]
            property real shown: wanted ? 1 : 0
            Behavior on shown { Move { ms: 760; curve: post.wanted ? Motion.swing : Motion.fold } }
            property bool full: Notifs.unread > 0
            anchors.right: centre.left
            anchors.rightMargin: 12
            height: 34
            width: 28 + letter.width + (tally.visible ? tally.width + 7 : 0) + (unfolded ? from.width + 10 : 0)
            visible: shown > 0.01
            transform: [
                Rotation { origin.x: post.width / 2; origin.y: -10; axis { x: 1; y: 0; z: 0 } angle: Motion.full ? -80 * (1 - post.shown) : 0 },
                Translate { y: -60 * (1 - Math.min(win.fall(2), post.shown)) }
            ]
            Behavior on width { Move { ms: 460 } }
            Sheet {
                anchors.fill: parent
                anchors.topMargin: -14
                elevation: 0.34
                color: post.full ? postTap.hovered ? Theme.mix(Theme.accent, Theme.ink, 0.12) : Theme.accent : Theme.paper
                border: post.full ? Theme.accent : Theme.line
                radii: Qt.vector4d(0, 0, 7, 20)
                Behavior on color { Tint {} }
            }
            Row {
                x: 14
                height: parent.height
                Glyph {
                    id: letter
                    name: post.full ? "mail" : "bell-off"; size: 18
                    color: post.full ? Theme.accentInk : Theme.ink2
                    anchors.verticalCenter: parent.verticalCenter
                    // Al llegar otra, la carta da un respingo.
                    transform: Rotation { id: hop; origin.x: 9; origin.y: 0 }
                    Connections { target: Notifs; function onArrived(): void { if (Motion.full) shake.restart(); } }
                    SequentialAnimation {
                        id: shake
                        Move { target: hop; property: "angle"; to: -16; ms: 120 }
                        Move { target: hop; property: "angle"; to: 12; ms: 170; curve: Motion.glide }
                        Move { target: hop; property: "angle"; to: 0; ms: 420; curve: Motion.swing }
                    }
                }
                Item { width: 7; height: 1; visible: tally.visible }
                Flip { id: tally; visible: post.full; anchors.verticalCenter: parent.verticalCenter; role: "serif"; size: 17; weight: 480; color: Theme.accentInk; text: Notifs.unread > 99 ? "99" : Math.max(1, Notifs.unread) }
                Item { width: 10; height: 1; visible: post.unfolded }
                T { id: from; visible: post.unfolded; anchors.verticalCenter: parent.verticalCenter; role: "serif"; size: 15; font.italic: true; color: Theme.accentInk; text: (post.names[0] ?? "") + (post.names.length > 1 ? ` y ${post.names.length - 1} más` : ""); width: Math.min(implicitWidth, 150) }
            }
            Tap {
                id: postTap
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: e => e.button === Qt.MiddleButton ? Notifs.quiet = !Notifs.quiet : Ui.toggle("notifications")
            }
        }

        // ---------------------------------------------------------- música
        Item {
            id: tune
            readonly property bool wanted: Media.active && (Config.appearance.mediaInBar ?? true)
            // Sonando se despliega con el título; en pausa se pliega hasta la portada.
            readonly property bool unfolded: Media.playing || Ui.open === "player" || tuneTap.hovered || tuneArt.hovered
            readonly property real room: Math.max(0, Math.min(260, right.x - x - 70))
            property real shown: wanted ? 1 : 0
            Behavior on shown { Move { ms: 620 } }
            x: centre.x + centre.width + 12
            height: 34
            width: 48 + (unfolded && song.width > 0 ? song.width + 11 : 0)
            visible: shown > 0.01
            transform: Translate { y: -60 * (1 - Math.min(win.fall(2), tune.shown)) }
            Behavior on width { Move { ms: 520 } }
            Sheet {
                anchors.fill: parent
                anchors.topMargin: -14
                elevation: 0.34
                radii: Qt.vector4d(0, 0, 20, 7)
            }
            Tap {
                id: tuneTap
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: e => e.button === Qt.MiddleButton ? Media.toggle() : Ui.toggle("player")
                readonly property Steps wheel: Steps {}
                onWheel: e => Audio.nudge(wheel.take(e))
            }
            Item {
                x: 14; y: 4
                width: 20; height: 24
                Cover { anchors.fill: parent; source: Media.art; decode: 80; foot: 3; direction: Media.direction; opacity: tuneArt.hovered ? 0.25 : Media.playing ? 1 : 0.7; Behavior on opacity { Move { ms: 220 } } }
                Glyph { anchors.centerIn: parent; name: Media.playing ? "pause" : "play"; size: 17; opacity: tuneArt.hovered ? 1 : 0; Behavior on opacity { Move { ms: 220 } } }
                Tap { id: tuneArt; anchors.margins: -5; onClicked: Media.toggle() }
            }
            Item {
                x: 45
                width: Math.max(0, tune.width - x - 8)
                height: parent.height
                clip: true
                Flip { id: song; anchors.verticalCenter: parent.verticalCenter; role: "serif"; size: 15; weight: 370; italic: true; color: Theme.ink2; maxWidth: tune.room; text: Media.title }
            }
        }

        // ---------------------------------------------------------- estado
        Item {
            id: right
            anchors.right: parent.right
            anchors.rightMargin: 14
            height: 34
            width: status.width + 28
            transform: Translate { y: -60 * (1 - win.fall(2)) }
            Behavior on width { Move { ms: 460 } }
            Sheet {
                anchors.fill: parent
                anchors.topMargin: -14
                elevation: 0.34
                radii: Qt.vector4d(0, 0, 7, 20)
            }
            Row {
                id: status
                anchors.right: parent.right
                anchors.rightMargin: 14
                height: parent.height
                spacing: 13
                Row {
                    visible: tray.count > 0
                    height: parent.height
                    spacing: 9
                    Repeater {
                        id: tray
                        // El de NetworkManager diría lo mismo que el nuestro, que está al lado.
                        model: ScriptModel { values: SystemTray.items.values.filter(i => i.id !== "nm-applet") }
                        Image {
                            id: trayIcon
                            required property var modelData
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16
                            sourceSize: Qt.size(32, 32)
                            source: modelData.icon
                            opacity: trayTap.hovered ? 1 : 0.82
                            Tap {
                                id: trayTap
                                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                onClicked: e => {
                                    if (e.button === Qt.MiddleButton)
                                        trayIcon.modelData.secondaryActivate();
                                    else if (e.button === Qt.LeftButton && !trayIcon.modelData.onlyMenu)
                                        trayIcon.modelData.activate();
                                    else if (trayIcon.modelData.hasMenu)
                                        menu.open();
                                }
                                onWheel: e => trayIcon.modelData.scroll(e.angleDelta.y, false)
                            }
                            QsMenuAnchor {
                                id: menu
                                menu: trayIcon.modelData.menu
                                anchor.item: trayIcon
                                anchor.edges: Edges.Bottom
                                anchor.gravity: Edges.Bottom
                            }
                        }
                    }
                    Rectangle { width: 1; height: 14; color: Theme.line; anchors.verticalCenter: parent.verticalCenter }
                }
                Glyph {
                    visible: Clip.paused
                    name: "private"; size: 17; color: Theme.accent
                    anchors.verticalCenter: parent.verticalCenter
                }
                // Estos dos llevan a su sección; el resto del estado abre el tocador. Con el botón central se encienden y apagan.
                Glyph {
                    visible: Blue.card
                    name: Blue.icon; size: 17
                    color: blueTap.hovered ? Theme.ink : Blue.linked.length ? Theme.accent : Blue.on ? Theme.ink2 : Theme.ink3
                    anchors.verticalCenter: parent.verticalCenter
                    Tap {
                        id: blueTap
                        anchors.margins: -6
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: e => e.button === Qt.MiddleButton ? Blue.toggle() : Ui.settings("network", "bluetooth")
                    }
                }
                Glyph {
                    name: Net.icon; size: 17
                    color: netTap.hovered ? Theme.ink : Net.connected ? Theme.ink2 : Theme.ink3
                    anchors.verticalCenter: parent.verticalCenter
                    Tap {
                        id: netTap
                        anchors.margins: -6
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: e => e.button === Qt.MiddleButton && Net.hasWifi ? Net.toggle() : Ui.settings("network", "net")
                    }
                }
                Glyph {
                    name: Audio.icon; size: 17
                    color: Audio.silent ? Theme.ink3 : Theme.ink2
                    anchors.verticalCenter: parent.verticalCenter
                }
                Glyph {
                    id: micGlyph
                    visible: Audio.micReady
                    name: Audio.micIcon; size: 17
                    color: Audio.micSilent ? Theme.ink3 : Theme.ink2
                    anchors.verticalCenter: parent.verticalCenter
                }
                Row {
                    visible: UPower.displayDevice?.isLaptopBattery ?? false
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    readonly property real level: UPower.displayDevice?.percentage ?? 0
                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        name: UPower.onBattery ? "battery" : "bolt"
                        size: 18
                        color: parent.level < 0.15 && UPower.onBattery ? Theme.bad : Theme.ink2
                    }
                    T { role: "label"; size: 12; color: Theme.ink2; text: Math.round(parent.level * 100) }
                }
            }
            Tap {
                z: -1
                readonly property Steps wheel: Steps {}
                // Con el cursor sobre el micrófono, la rueda ajusta el micrófono.
                readonly property bool onMic: micGlyph.visible && mouseX >= mapFromItem(micGlyph, 0, 0).x - 6 && mouseX <= mapFromItem(micGlyph, micGlyph.width, 0).x + 6
                onClicked: Ui.toggle("control")
                onWheel: e => { const n = wheel.take(e); onMic ? Audio.nudgeMic(n) : Audio.nudge(n); }
            }
        }
    }
}
