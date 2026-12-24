// La carta de una aplicación: una tira en acordeón, con un aviso en cada pliego. El que se lee está extendido.
// Si es más larga que la pantalla no se recorta: sube o vuelve a entrar en el sobre.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs.core
import qs.design

Item {
    id: root
    property var notes: []
    property var current: null              // el aviso que se lee
    property real out: 1                    // 0 doblada dentro del sobre, 1 fuera
    property real room: 460                 // alto a la vista por encima de la boca
    signal picked(note: var)
    signal opened(note: var)
    signal thrown(note: var)
    signal pressed(note: var, action: var)

    readonly property int index: Math.max(0, notes.indexOf(current))
    readonly property int tail: 84          // papel que se queda dentro
    // Al abrir el sobre los pliegos se crean después que esto: sin mirar cuántos hay, seguiría sin ver el primero.
    readonly property Item reading: { leaves.count; return leaves.itemAt(index); }
    readonly property real length: strip.height - tail
    // Cuánta tira sigue dentro del sobre: nada si cabe entera; si no, lo justo para tener a la vista lo que se lee.
    property real sunk: length <= room ? 0 : Math.max(0, Math.min(length - room, length - room * 0.56 - (reading ? reading.y + reading.height / 2 : 0)))
    Behavior on sunk { enabled: root.out > 0.999 && Motion.full; Move { ms: 460 } }

    Sheet { x: 6; width: parent.width - 12; y: strip.y + 4; height: strip.height - 8; elevation: 0.55; radius: 3; color: Theme.paper; borderOpacity: 0; visible: root.out > 0.05 }
    Column {
        id: strip
        width: parent.width
        y: (root.sunk - root.length) * Math.min(1, root.out) + (1 - Math.min(1, root.out)) * 30
        Repeater {
            id: leaves
            model: ScriptModel { values: root.notes }
            Item {
                id: leaf
                required property var modelData
                required property int index
                readonly property bool on: root.current === modelData
                readonly property bool critical: modelData?.urgency === NotificationUrgency.Critical
                property bool fresh: false
                Component.onCompleted: fresh = Notifs.fresh(modelData)
                property real grow: on ? 1 : 0
                Behavior on grow { enabled: Motion.full; Move { ms: 460 } }
                property real gone: 0           // se está tirando
                // Cada pliego se abre un poco después que el anterior.
                readonly property real wake: Math.min(6, index) * 0.05
                readonly property real spread: Math.max(0, Math.min(1.04, (root.out - wake) / (1 - 0.3))) * (1 - gone)
                readonly property real natural: 46 + (page.implicitHeight + 40 - 46) * grow
                width: strip.width
                height: 5 * (1 - gone) + (natural - 5) * Math.min(1, spread)

                readonly property real depth: 7 + 9 * (1 - Math.min(1, spread))
                ShaderEffect {
                    width: parent.width; height: parent.height + 0.6
                    readonly property bool odd: leaf.index % 2 === 1
                    readonly property real fold: (1 - leaf.grow * 0.75) * (Theme.dark ? 1.5 : 1) * (1 + 1.6 * (1 - Math.min(1, leaf.spread)))
                    readonly property real above: odd ? leaf.depth : 0
                    readonly property real below: odd ? 0 : leaf.depth
                    readonly property real lightTop: odd ? 1 - 0.085 * fold : 1
                    readonly property real lightBottom: odd ? 1 - 0.01 * fold : 1 - 0.045 * fold
                    readonly property real ridge: leaf.index === 0 ? 0 : odd ? -1 : 1
                    readonly property real grain: Theme.grain
                    readonly property real pad0: 0
                    readonly property vector2d size: Qt.vector2d(width, height)
                    readonly property color paper: tap.hovered && !leaf.on ? Theme.mix(face, Theme.accent, 0.08) : face
                    readonly property color face: Theme.dark ? Theme.mix(Theme.paper, Theme.raised, 0.4 + 0.6 * leaf.grow) : Theme.mix(Theme.paper, "#ffffff", 0.35 + 0.45 * leaf.grow)
                    readonly property color edge: Theme.alpha(Theme.dark ? Theme.ink : "#ffffff", Theme.dark ? 0.10 : 0.5)
                    fragmentShader: Qt.resolvedUrl("../shaders/leaf.frag.qsb")
                }
                Tap {
                    id: tap
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: e => e.button === Qt.RightButton ? leaf.toss() : leaf.on ? root.opened(leaf.modelData) : root.picked(leaf.modelData)
                }
                // Se dobla sobre sí misma y desaparece entre las demás.
                function toss(): void { if (!Motion.full) root.thrown(modelData); else if (!away.running) away.start(); }
                SequentialAnimation {
                    id: away
                    Move { target: leaf; property: "gone"; to: 1; ms: 300; curve: Motion.glide }
                    ScriptAction { script: root.thrown(leaf.modelData) }
                }

                // Inclinado, el papel se ve más bajo: lo escrito también.
                Item {
                    anchors.fill: parent
                    opacity: Math.max(0, Math.min(1, leaf.spread * 1.6 - 0.6))
                    visible: opacity > 0
                    transform: Scale { yScale: Math.min(1, leaf.spread) }
                    // Plegado: una línea.
                    Item {
                        width: parent.width; height: 46
                        opacity: Math.max(0, 1 - leaf.grow * 2.4)
                        visible: opacity > 0
                        Rectangle { visible: leaf.fresh; x: 22; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: leaf.critical ? Theme.bad : Theme.accent }
                        T { x: 38; width: parent.width - 130; anchors.verticalCenter: parent.verticalCenter; role: "serif"; size: 17; text: leaf.modelData?.summary || Notifs.prose(leaf.modelData).replace(/<[^>]*>/g, " "); color: leaf.critical ? Theme.bad : Theme.ink }
                        T { anchors { right: parent.right; rightMargin: 28; verticalCenter: parent.verticalCenter } role: "mono"; size: 12; text: Notifs.clock(leaf.modelData) }
                    }
                    // Extendido.
                    Column {
                        id: page
                        x: 38; y: 20
                        width: parent.width - 76
                        spacing: 7
                        opacity: Math.max(0, leaf.grow * 1.8 - 0.8)
                        visible: leaf.grow > 0.01
                        Item {
                            width: parent.width; height: 20
                            T { anchors.verticalCenter: parent.verticalCenter; role: "caption"; text: (leaf.critical ? "Urgente, " : "") + Notifs.ago(leaf.modelData, Clock.now); color: leaf.critical ? Theme.bad : Theme.ink3 }
                            Glyph {
                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                name: "trash"; size: 17; color: bin.hovered ? Theme.bad : Theme.ink3
                                Tap { id: bin; anchors.margins: -8; onClicked: leaf.toss() }
                            }
                        }
                        Item {
                            width: parent.width
                            height: Math.max(words.implicitHeight, photo.visible ? photo.height : 0)
                            Column {
                                id: words
                                width: parent.width - (photo.visible ? photo.width + 22 : 0)
                                spacing: 9
                                T { width: parent.width; visible: text !== ""; role: "title"; size: 27; weight: 330; text: leaf.modelData?.summary ?? ""; wrapMode: Text.Wrap; maximumLineCount: 3 }
                                T {
                                    id: prose
                                    width: parent.width
                                    visible: text !== ""
                                    textFormat: Text.StyledText
                                    Component.onCompleted: text = Qt.binding(() => Notifs.prose(leaf.modelData))
                                    size: 14.5; color: Theme.ink2; linkColor: Theme.accent; lineHeight: 1.28
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 9
                                    onLinkActivated: url => { if (/^https?:/.test(url)) Qt.openUrlExternally(url); }
                                }
                            }
                            Masked { id: photo; anchors.right: parent.right; visible: (leaf.modelData?.image ?? "") !== ""; width: 96; height: 112; decode: 300; source: leaf.on ? leaf.modelData?.image ?? "" : source; radii: Qt.vector4d(48, 48, 6, 6) }
                        }
                        Flow {
                            width: parent.width
                            spacing: 8
                            topPadding: visible ? 7 : 0
                            visible: acts.count > 0
                            Repeater {
                                id: acts
                                model: Notifs.choices(leaf.modelData)
                                Button { required property var modelData; required property int index; implicitHeight: 34; focusable: false; kind: index ? "plain" : "solid"; text: modelData.text; onClicked: root.pressed(leaf.modelData, modelData) }
                            }
                        }
                    }
                }
            }
        }
        Item {
            width: strip.width; height: root.tail
            Rectangle { anchors.fill: parent; anchors.margins: 0; anchors.leftMargin: leaves.count % 2 ? 7 : 0; anchors.rightMargin: anchors.leftMargin; color: Theme.dark ? Theme.paper : Theme.mix(Theme.paper, "#ffffff", 0.2) }
        }
    }
    function toss(): void { reading?.toss(); }
}
