// Temas de iconos. Cada tarjeta guarda sus iconos plegados; la elegida los despliega.
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core
import qs.design

ColumnLayout {
    id: root
    readonly property int few: 8
    property bool all: false
    readonly property var item: Icons.items[Icons.current]
    Layout.fillWidth: true
    spacing: 16
    Component.onCompleted: { Icons.watching = true; Icons.scan(); }
    Component.onDestruction: Icons.watching = false

    Heading { text: "Iconos" }
    Setting {
        title: "Tema de iconos"
        note: Icons.missing ? `«${Icons.missing}» ya no está instalado: se usan los de Plissé.`
            : Icons.current === Icons.own ? "Carpetas plisadas del color de tu acento; el resto, de Breeze."
            : root.item?.adapts ? "Tiene variante clara y oscura: cambia sola con el modo." : "Se aplica al momento en Dolphin, el lanzador y los avisos."
        Button { icon: "refresh"; text: "Buscar"; enabled: !Icons.loading; onClicked: Icons.scan() }
    }
    Flow {
        Layout.fillWidth: true
        spacing: 10
        Repeater {
            model: ScriptModel { values: root.all ? Icons.order : Icons.order.slice(0, root.few) }
            Item {
                id: card
                required property string modelData
                readonly property var info: Icons.items[modelData] ?? ({})
                readonly property bool on: Icons.current === modelData
                readonly property bool hot: tap.hovered || activeFocus
                // 0 plegado · 1 desplegado; al pasar el cursor se entreabre.
                property real spread: on ? 1 : hot ? 0.45 : 0
                Behavior on spread { Move { ms: 520; curve: Motion.swing } }
                width: 176; height: 92
                activeFocusOnTab: true
                Keys.onSpacePressed: Icons.pick(modelData)
                Keys.onReturnPressed: Icons.pick(modelData)
                Sheet {
                    anchors.fill: parent
                    radius: 10
                    petal: card.on ? 34 : card.hot ? 22 : 16
                    color: card.on ? Theme.bloom : Theme.raised
                    border: card.on ? Theme.accent : Theme.line
                    borderOpacity: 1
                    Behavior on petal { Move { ms: 420; curve: Motion.swing } }
                    Behavior on color { Tint {} }
                }
                Repeater {
                    model: 5
                    Image {
                        required property int index
                        x: 14 + index * (13 + 16.5 * card.spread)
                        y: 14
                        z: 5 - index
                        width: 28; height: 28
                        sourceSize { width: 56; height: 56 }
                        source: card.info.samples?.[index] ? "file://" + encodeURI(card.info.samples[index]) : ""
                        asynchronous: true
                        retainWhileLoading: true
                        scale: 1 - index * 0.11 * (1 - card.spread)       // los de detrás se alejan
                    }
                }
                T {
                    x: 14; y: 56
                    width: card.width - 28 - (card.on ? 12 : 0)
                    role: "serif"; size: 18
                    font.italic: card.on
                    text: card.info.name ?? ""
                    elide: Text.ElideRight
                    color: card.on ? Theme.bloomInk : Theme.ink
                }
                Ring { on: card.activeFocus; petal: card.on ? 38 : 20 }
                Tap { id: tap; onClicked: Icons.pick(card.modelData) }
            }
        }
    }
    Button {
        visible: Icons.order.length > root.few
        text: root.all ? "Ver menos" : `Ver los ${Icons.order.length} temas`
        onClicked: root.all = !root.all
    }
    Setting {
        visible: Icons.current !== Icons.own
        title: "Conservar las carpetas de Plissé"; note: `Las carpetas siguen tomando tu acento; el resto viene de ${root.item?.name ?? "el tema elegido"}.`
        Toggle { checked: Config.appearance.pleatedFolders ?? false; onToggled: v => Config.set("appearance", "pleatedFolders", v) }
    }
    T {
        role: "caption"
        text: "Para añadir más, instálalos con pacman o desde el AUR, o copia su carpeta en ~/.local/share/icons, y pulsa Buscar."
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        Layout.maximumWidth: 640
    }
}
