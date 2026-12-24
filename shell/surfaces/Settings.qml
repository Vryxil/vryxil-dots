// Ajustes (SUPER + ,). Un acordeón de lomos: la sección activa se despliega y las demás quedan plegadas.
import QtQuick
import qs.core
import qs.design
import qs.surfaces.settings

Overlay {
    id: overlay
    name: "settings"
    openMs: 660
    closeMs: 400

    FocusScope {
        id: root
        focus: true
        readonly property var sections: [
            { id: "display", name: "Pantalla", icon: "display", page: display },
            { id: "network", name: "Conectividad", icon: "wifi", page: network },
            { id: "sound", name: "Sonido", icon: "volume", page: sound },
            { id: "wallpapers", name: "Fondos", icon: "gallery", page: wallpapers },
            { id: "appearance", name: "Apariencia", icon: "palette", page: appearance },
            { id: "apps", name: "Aplicaciones", icon: "apps", page: programs },
            { id: "clipboard", name: "Portapapeles", icon: "clipboard", page: clipboard },
            { id: "keys", name: "Atajos y touchpad", icon: "keyboard", page: keys },
            { id: "about", name: "Acerca de", icon: "info", page: about }
        ]
        readonly property int active: Math.max(0, sections.findIndex(s => s.id === Ui.section))
        function go(d: int): void { Ui.section = sections[(active + d + sections.length) % sections.length].id; }

        Component { id: display; DisplayPage {} }
        Component { id: sound; SoundPage {} }
        Component { id: wallpapers; WallpapersPage {} }
        Component { id: appearance; AppearancePage {} }
        Component { id: network; NetworkPage {} }
        Component { id: programs; AppsPage {} }
        Component { id: clipboard; ClipboardPage {} }
        Component { id: keys; KeysPage {} }
        Component { id: about; AboutPage {} }

        function hop(forward: bool): void {
            const from = Window.activeFocusItem ?? root;
            let item = from.nextItemInFocusChain(forward);
            item?.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
        }
        Keys.onPressed: e => {
            const ctrl = e.modifiers & Qt.ControlModifier, alt = e.modifiers & Qt.AltModifier;
            e.accepted = true;
            if (e.key === Qt.Key_Tab && ctrl || e.key === Qt.Key_PageDown || e.key === Qt.Key_Right && alt) go(1);
            else if (e.key === Qt.Key_Backtab && ctrl || e.key === Qt.Key_PageUp || e.key === Qt.Key_Left && alt) go(-1);
            else if (e.key === Qt.Key_Down) hop(true);
            else if (e.key === Qt.Key_Up) hop(false);
            else if (alt && e.key >= Qt.Key_1 && e.key < Qt.Key_1 + sections.length) Ui.section = sections[e.key - Qt.Key_1].id;
            else e.accepted = false;
        }

        Pleat {
            id: book
            anchors.centerIn: parent
            width: Math.min(1328, root.width - 60)
            height: Math.min(740, root.height - 110)
            progress: overlay.progress
            vertical: false
            hinge: 0.5
            folds: 3
            stagger: 1.1
            bleed: 56
            readonly property real spine: 56
            readonly property real room: width - spine * root.sections.length
            readonly property real total: Array.from({ length: leaves.count }, (_, i) => leaves.itemAt(i)?.share ?? 0).reduce((a, b) => a + b, 0)

            Sheet { anchors.fill: parent; elevation: 1; radius: 14; petal: 60 }
            MouseArea { anchors.fill: parent }

            Row {
                anchors.fill: parent
                Repeater {
                    id: leaves
                    model: root.sections
                    Item {
                        id: leaf
                        required property var modelData
                        required property int index
                        readonly property bool on: index === root.active
                        property real open: on ? 1 : 0
                        Behavior on open { Move { ms: 620; curve: Motion.steady } }
                        // La que se abre tira de los lomos y la que se cierra cede ese mismo sitio: entre las dos llenan el libro.
                        readonly property real share: open > 0.001 ? page.reachAt(open) + 0.0001 : 0
                        readonly property real part: book.total > 0 ? share / book.total : 0
                        width: book.spine + book.room * part
                        height: book.height

                        // Lomo
                        Item {
                            width: book.spine
                            height: parent.height
                            // Valle y cresta alternos: el papel plegado se lee por la luz, no por líneas.
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 1
                                topLeftRadius: leaf.index === 0 ? 13 : 0
                                bottomLeftRadius: leaf.index === 0 ? 13 : 0
                                topRightRadius: leaf.index === root.sections.length - 1 && !leaf.on ? 13 : 0
                                bottomRightRadius: leaf.index === root.sections.length - 1 && !leaf.on ? 59 : 0
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0; color: leaf.on ? Theme.bloom : Theme.alpha(leaf.index % 2 ? Theme.raised : Theme.shadow, leaf.index % 2 ? 0.95 : Theme.dark ? 0.42 : 0.09) }
                                    GradientStop { position: 1; color: leaf.on ? Theme.mix(Theme.bloom, Theme.paper, 0.35) : Theme.alpha(leaf.index % 2 ? Theme.raised : Theme.shadow, leaf.index % 2 ? 0.25 : 0) }
                                }
                            }
                            Rectangle {
                                anchors { fill: parent; margins: 1 }
                                color: Theme.raised
                                opacity: spineTap.hovered && !leaf.on ? 0.8 : 0
                                visible: opacity > 0
                                Behavior on opacity { NumberAnimation { duration: Motion.d(200) } }
                            }
                            Glyph {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 24
                                name: leaf.modelData.icon
                                size: 20
                                color: leaf.on ? Theme.bloomInk : spineTap.hovered ? Theme.ink : Theme.ink3
                            }
                            T {
                                // El nombre recorre el lomo, como en un libro.
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height - 30 - implicitWidth / 2 - height / 2 - (leaf.index === root.sections.length - 1 && !leaf.on ? 22 : 0)
                                width: implicitWidth
                                rotation: -90
                                role: "serif"
                                size: 21
                                weight: 340
                                font.italic: leaf.on
                                text: leaf.modelData.name
                                color: leaf.on ? Theme.bloomInk : spineTap.hovered ? Theme.ink : Theme.ink2
                                Behavior on color { Tint {} }
                            }
                            Tap { id: spineTap; onClicked: Ui.section = leaf.modelData.id }
                        }
                        // Hoja
                        Item {
                            x: book.spine
                            width: parent.width - x
                            height: parent.height
                            clip: true
                            Pleat {
                                id: page
                                width: book.room
                                height: parent.height
                                progress: fit(leaf.part)        // el papel llega justo hasta el lomo siguiente
                                vertical: false
                                folds: 3
                                // Quieta, la página no tiene papel propio: es el del libro. Solo hace falta para que se doble.
                                Sheet {
                                    readonly property bool last: leaf.index === root.sections.length - 1
                                    anchors.fill: parent
                                    visible: page.folding
                                    radii: Qt.vector4d(0, last ? 14 : 0, last ? 60 : 0, 0)
                                    borderOpacity: last ? 0.5 : 0
                                }
                                Loader {
                                    anchors.fill: parent
                                    active: leaf.on || leaf.open > 0.001     // la página se crea antes de que la hoja empiece a moverse
                                    focus: leaf.on
                                    sourceComponent: leaf.modelData.page
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
