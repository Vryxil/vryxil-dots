// Sesión (SUPER + Escape). Una arcada: la puerta elegida se abre y deja ver la luz.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "session"
    openMs: 640
    closeMs: 380

    FocusScope {
        id: root
        focus: true
        property int at: 0
        property bool sure: false
        readonly property var doors: [
            { name: "Bloquear", icon: "lock", run: [Config.bin, "lock"] },
            { name: "Suspender", icon: "sleep", run: ["sh", "-c", `"$1" lock & sleep 1; exec systemctl suspend`, "sh", Config.bin] },
            { name: "Salir", icon: "logout", ask: "Se cerrarán las ventanas abiertas", run: ["hyprctl", "eval", "hl.dispatch(hl.dsp.exit())"] },
            { name: "Reiniciar", icon: "restart", ask: "Se cerrará todo y el equipo se reiniciará", run: ["systemctl", "reboot"] },
            { name: "Apagar", icon: "power", ask: "Se cerrará todo y el equipo se apagará", run: ["systemctl", "poweroff"] }
        ]
        onAtChanged: sure = false
        function enter(): void {
            const door = doors[at];
            if (door.ask && !sure) { sure = true; return; }
            Ui.hide();
            Quickshell.execDetached(door.run);
        }
        Keys.onPressed: e => {
            e.accepted = true;
            if (e.key === Qt.Key_Left) at = Math.max(0, at - 1);
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) at = Math.min(doors.length - 1, at + 1);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) enter();
            else e.accepted = false;
        }

        Pleat {
            anchors.centerIn: parent
            width: Math.min(1000, root.width - 60)
            height: 430
            progress: overlay.progress
            vertical: false
            hinge: 0.5
            folds: 3
            stagger: 1.1
            bleed: 56
            Sheet { anchors.fill: parent; elevation: 1; radius: 16; petal: 64 }
            MouseArea { anchors.fill: parent }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 44
                readonly property real gap: 20
                spacing: gap
                Repeater {
                    model: root.doors
                    Item {
                        id: door
                        required property var modelData
                        required property int index
                        readonly property bool on: root.at === index
                        property real swing: on ? 1 : 0
                        Behavior on swing { Move { ms: 720 } }
                        width: (Math.min(1000, root.width - 60) - 80 - 80) / 5
                        height: 252
                        // Umbral: lo que se ve al abrir.
                        Sheet {
                            anchors.fill: parent
                            radii: Qt.vector4d(width / 2, width / 2, 5, 5)
                            color: Theme.mix(Theme.sunken, root.sure && door.on ? Theme.bad : Theme.accent, door.swing)
                            border: door.on ? Theme.accent : Theme.line
                        }
                        Glyph {
                            anchors { horizontalCenter: parent.horizontalCenter; horizontalCenterOffset: 12; verticalCenter: parent.verticalCenter }
                            name: door.modelData.icon
                            size: 38
                            color: root.sure && door.on ? Theme.badInk : Theme.accentInk
                            opacity: Math.max(0, door.swing * 1.8 - 0.8)
                            scale: 0.8 + 0.2 * door.swing
                        }
                        // Hoja: gira sobre el quicio izquierdo.
                        Item {
                            anchors.fill: parent
                            transform: Rotation { origin.x: 0; origin.y: door.height / 2; axis { x: 0; y: 1; z: 0 } angle: Motion.none ? (door.on ? 80 : 0) : 66 * door.swing }
                            Sheet {
                                anchors.fill: parent
                                radii: Qt.vector4d(width / 2, width / 2, 5, 5)
                                color: Theme.mix(tap.hovered ? Theme.bloom : Theme.raised, Theme.bloom, door.swing)
                                border: Theme.line
                                Behavior on color { Tint {} }
                            }
                            Rectangle {
                                // Moldura interior y pomo.
                                anchors { fill: parent; margins: 13 }
                                color: "transparent"
                                border { width: 1; color: Theme.alpha(Theme.ink, 0.12) }
                                topLeftRadius: width / 2; topRightRadius: width / 2; bottomLeftRadius: 3; bottomRightRadius: 3
                            }
                            Rectangle { x: parent.width - 28; y: parent.height * 0.6; width: 6; height: 6; radius: 3; color: Theme.accent }
                            Glyph {
                                anchors.centerIn: parent
                                name: door.modelData.icon; size: 28
                                color: Theme.ink2
                                opacity: 1 - Math.min(1, door.swing * 2.5)
                            }
                        }
                        T {
                            anchors { top: parent.bottom; topMargin: 16; horizontalCenter: parent.horizontalCenter }
                            role: "serif"; size: 21
                            font.italic: door.on
                            text: door.modelData.name
                            color: door.on ? Theme.ink : Theme.ink3
                        }
                        Tap { id: tap; onEntered: root.at = door.index; onClicked: root.enter() }
                    }
                }
            }
            T {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 26 }
                role: "body"
                color: root.sure ? Theme.bad : Theme.ink3
                text: root.sure ? `${root.doors[root.at].ask}. Pulsa Enter otra vez para seguir.` : "Elige con ← → y entra con Enter"
            }
        }
    }
}
