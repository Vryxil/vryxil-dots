// Un oficio (navegador, imágenes…) y quien lo hace. Plegado enseña la elegida; desplegado, todas las candidatas.
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.core
import qs.design

Fold {
    id: root
    property var info: ({})
    signal toggled()
    signal picked(string app)
    readonly property var face: ({
        browser: { icon: "globe", note: "Enlaces y páginas web" },
        mail: { icon: "mail", note: "Direcciones de correo" },
        files: { icon: "folder", note: "Carpetas y Super + E" },
        terminal: { icon: "terminal", note: "Super + Intro y programas de consola" },
        text: { icon: "text", note: "Notas, código y configuración" },
        images: { icon: "image", note: "Fotos, dibujos y capturas" },
        video: { icon: "film", note: "Películas y grabaciones" },
        music: { icon: "music", note: "Canciones y audio" },
        pdf: { icon: "page", note: "Documentos PDF" },
        archives: { icon: "box", note: "ZIP, 7Z, TAR y parecidos" }
    }[info.id] ?? { icon: "apps", note: "" })
    readonly property var items: info.items ?? []
    readonly property var chosen: items.find(i => i.id === info.current) ?? null
    readonly property bool empty: items.length === 0
    readonly property string remark: {
        if (empty) return `No hay ninguna instalada. Por ejemplo: sudo pacman -S ${info.hint}`;
        if (info.pinned) return `Tu user.lua fija «${info.pinned}» para el atajo, y manda sobre esto.`;
        if (info.missing) return "La que tenías ya no está instalada. Elige otra.";
        if (!chosen) return info.id === "files" ? "Super + E abre Dolphin. En lo demás, cada programa decide." : face.note + ". Cada programa decide por su cuenta.";
        const apart = info.apart ?? [];
        if (apart.length) return apart.map(a => `${a.types.length > 1 ? a.types.slice(0, -1).join(", ") + " y " + a.types[a.types.length - 1] : a.types[0]}: ${a.app}`).join(" · ");
        if (info.id === "terminal" && chosen.id !== "kitty.desktop") return face.note + ". Los colores de Plissé solo visten a Kitty.";
        return face.note;
    }
    function choose(app: string): void { focusHead(); picked(app); }

    icon: face.icon; title: info.name ?? ""; note: remark
    noteColor: info.missing && !empty ? Theme.warn : Theme.ink3
    able: !empty
    onPressed: toggled()
    onUnfold: toggled()
    trailing: [
        IconImage {
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 26
            visible: root.chosen !== null && source.toString() !== ""
            source: root.chosen?.icon ? Icons.path(root.chosen.icon) : ""
        },
        T {
            anchors.verticalCenter: parent.verticalCenter
            role: "serif"; size: 18
            font.italic: root.open || !root.chosen
            width: Math.min(implicitWidth, 210)
            text: root.empty ? "Ninguna" : root.chosen?.name ?? "Sin elegir"
            color: root.chosen ? Theme.ink : Theme.ink3
        }
    ]
    Flow {
        id: tiles
        width: parent.width
        spacing: 8
        Repeater {
            model: root.items
            Item {
                id: tile
                required property var modelData
                readonly property bool on: modelData.id === root.info.current
                readonly property bool hot: hover.hovered || activeFocus
                width: (tiles.width - 16) / 3; height: 54
                activeFocusOnTab: root.open
                Keys.onReturnPressed: root.choose(modelData.id)
                Keys.onSpacePressed: root.choose(modelData.id)
                Sheet {
                    anchors.fill: parent
                    radius: 9
                    petal: tile.on ? 27 : tile.hot ? 22 : 14
                    color: tile.on ? Theme.bloom : tile.hot ? Theme.mix(Theme.paper, Theme.veil, 0.7) : Theme.paper
                    border: tile.on ? Theme.accent : Theme.line
                    borderOpacity: 0.9
                    Behavior on petal { Move { ms: 360; curve: Motion.swing } }
                    Behavior on color { Tint {} }
                }
                IconImage {
                    id: icon
                    x: 13; anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 28
                    source: tile.modelData.icon ? Icons.path(tile.modelData.icon) : ""
                    visible: source.toString() !== ""
                    scale: tile.hot ? 1.08 : 1
                    Behavior on scale { Move { ms: 320; curve: Motion.swing } }
                }
                Glyph { anchors.centerIn: icon; visible: !icon.visible; name: "apps"; size: 22; color: Theme.ink3 }
                T {
                    x: 53; width: parent.width - x - 18
                    anchors.verticalCenter: parent.verticalCenter
                    role: "label"
                    text: tile.modelData.name
                    color: tile.on ? Theme.bloomInk : tile.hot ? Theme.ink : Theme.ink2
                }
                Ring { on: tile.activeFocus; petal: 24 }
                Tap { id: hover; onClicked: root.picked(tile.modelData.id) }
            }
        }
    }
}
