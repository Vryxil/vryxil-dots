// Acerca de: el colofón del libro.
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.core
import qs.design

FocusScope {
    id: root
    readonly property var facts: Known.about
    Process {
        running: true
        command: [Config.bin, "about"]
        stdout: StdioCollector { onStreamFinished: try { const now = JSON.parse(text); if (JSON.stringify(now) !== JSON.stringify(Known.about)) Known.about = now; } catch (e) {} }
    }
    property real bloom: 0
    Component.onCompleted: bloom = 1
    Behavior on bloom { Move { ms: 1500 } }

    // Portada: una arquería que se abre hasta el fondo de pantalla.
    Item {
        id: cover
        x: 40; y: 34
        width: 268
        height: parent.height - 68
        Repeater {
            model: 6
            Sheet {
                id: arch
                required property int index
                readonly property real k: 1 - index * 0.135 * root.bloom
                width: cover.width * k
                height: cover.height * (0.36 + 0.64 * k)
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                radii: Qt.vector4d(width / 2, width / 2, index ? 0 : 4, index ? 0 : 4)
                elevation: 0
                color: Theme.mix(Theme.bloom, Theme.accent, Math.pow(index / 5, 1.4))
                border: Theme.accent
                borderOpacity: 0.22
            }
        }
        Masked {
            width: cover.width * (1 - 6 * 0.135 * root.bloom)
            height: cover.height * (0.36 + 0.64 * (1 - 6 * 0.135 * root.bloom))
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
            radii: Qt.vector4d(width / 2, width / 2, 0, 0)
            decode: 900
            source: Wallpapers.current.preview ? "file://" + Wallpapers.current.preview : ""
        }
    }
    ColumnLayout {
        anchors { left: cover.right; right: parent.right; top: parent.top; bottom: parent.bottom; leftMargin: 44; rightMargin: 40; topMargin: 30; bottomMargin: 34 }
        spacing: 0
        opacity: 0.2 + 0.8 * root.bloom
        T { role: "display"; size: 84; text: "Plissé"; Layout.leftMargin: -4 }
        T { role: "serif"; size: 19; font.italic: true; color: Theme.ink2; text: "Lo activo se despliega; lo demás permanece plegado."; Layout.fillWidth: true; wrapMode: Text.WordWrap }
        T { Layout.topMargin: 10; role: "mono"; text: "Versión " + (root.facts.version ?? "") }

        T {
            Layout.topMargin: 24; Layout.fillWidth: true; wrapMode: Text.WordWrap; color: Theme.ink2; lineHeight: 1.35
            text: "Un escritorio de papel y tela plisada para Arch Linux y Hyprland. Superficies mate, luz rasante y un único gesto para todo: desplegar."
        }
        GridLayout {
            Layout.topMargin: 22
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 22
            rowSpacing: 9
            component Key: T { role: "caption"; size: 13; Layout.alignment: Qt.AlignTop; Layout.preferredWidth: 92 }
            component Value: T { size: 13; Layout.fillWidth: true; wrapMode: Text.WordWrap; lineHeight: 1.25 }
            Key { text: "Desarrollo" } Value { text: "Vryxil" }
            Key { text: "Construido con" } Value { text: (root.facts.stack ?? []).join(", ") }
            Key { text: "Tipografía" } Value { text: "Newsreader (Production Type), Hanken Grotesk (Alfredo Marco Pradil) y DM Mono (Colophon Foundry), bajo licencia SIL OFL" }
            Key { text: "Fondos" } Value { text: "Generados para Plissé con un trazador de rayos propio" }
            Key { text: "Licencia" } Value { text: "GPL-3.0. Software libre, sin garantía" }
            Key { text: "Este equipo" } Value { text: (root.facts.system ?? []).join(", ") }
        }
        Item { Layout.fillHeight: true }
        Row {
            spacing: 8
            Button { focus: true; icon: "external"; text: "Repositorio"; onClicked: { Qt.openUrlExternally("https://github.com/Vryxil/vryxil-dots"); Ui.hide(); } }
            Button { icon: "text"; text: "Documentación"; onClicked: { Qt.openUrlExternally("https://github.com/Vryxil/vryxil-dots/tree/main/docs"); Ui.hide(); } }
        }
    }
}
