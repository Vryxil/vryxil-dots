// Cómo suenan los avisos: cuánto, y por qué aplicaciones suena Plissé.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.design

ColumnLayout {
    id: root
    spacing: 10
    // Las que han avisado alguna vez, las que tienen una regla y las que se sabe que suenan solas.
    readonly property var apps: [...new Set([...Object.keys(Chime.known), ...Chime.always, ...Chime.never, ...Object.keys(Chime.solo)])]
        .sort((a, b) => called(a).localeCompare(called(b)))
    // Una fila por fotograma: la pestaña responde igual con tres aplicaciones que con treinta.
    property int laid: 0
    FrameAnimation { running: root.laid < root.apps.length; onTriggered: root.laid++ }
    function called(key: string): string { return DesktopEntries.byId(key)?.name || Chime.known[key] || key; }

    Item {
        Layout.fillWidth: true
        implicitHeight: board.implicitHeight + 38
        Sheet { anchors.fill: parent; radius: 12; petal: 44; color: Theme.raised }
        ColumnLayout {
            id: board
            anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 24; rightMargin: 24 }
            spacing: 14
            RowLayout {
                spacing: 14
                Glyph { name: "bell"; size: 24; color: Chime.enabled ? Theme.accent : Theme.ink3 }
                T { Layout.fillWidth: true; role: "serif"; size: 23; weight: 370; text: Chime.enabled ? "Cristal y papel" : "En silencio" }
                Toggle { checked: Chime.enabled; onToggled: v => Config.set("sounds", "enabled", v) }
            }
            RowLayout {
                spacing: 14
                enabled: Chime.enabled
                opacity: enabled ? 1 : 0.45
                Behavior on opacity { Move { ms: 260 } }
                Pleats {
                    shy: true; Layout.fillWidth: true; implicitHeight: 32; count: 44; step: 0.02
                    value: slide.running ? slide.aim : Chime.volume / 100
                    onMoved: v => { slide.aim = Math.max(0.01, v); slide.restart(); }
                    // Se guarda, y se oye, al soltar: no a cada paso.
                    Timer { id: slide; property real aim: 0; interval: 220; onTriggered: { Config.set("sounds", "volume", Math.round(aim * 100)); Chime.play("aviso", ""); } }
                }
                T { Layout.preferredWidth: 46; horizontalAlignment: Text.AlignRight; role: "serif"; size: 25; text: Math.round((slide.running ? slide.aim : Chime.volume / 100) * 100) }
            }
            RowLayout {
                spacing: 8
                enabled: Chime.enabled
                opacity: enabled ? 1 : 0.45
                Behavior on opacity { Move { ms: 260 } }
                Repeater {
                    model: [{ name: "aviso", label: "Un aviso" }, { name: "regreso", label: "Al volver" }, { name: "urgente", label: "Urgente" }, { name: "toque", label: "Un detalle" }]
                    Button { required property var modelData; icon: "play"; text: modelData.label; onClicked: Chime.play(modelData.name, "") }
                }
            }
        }
    }
    Setting {
        Layout.topMargin: 8
        title: "También en los programas"
        note: Config.data.sounds?.programs ?? true ? "Los que piden sus sonidos al escritorio, como Dolphin, usan estos mismos." : "Cada programa usa los que tuviera antes."
        Toggle { checked: Config.data.sounds?.programs ?? true; onToggled: v => { Config.set("sounds", "programs", v); Theme.refresh(); } }
    }
    Heading { Layout.topMargin: 6; text: "Por quién suena" }
    Repeater {
        model: ScriptModel { values: root.apps.slice(0, root.laid) }
        Fold {
            id: row
            required property string modelData
            readonly property string rule: Chime.rule(modelData)
            readonly property bool alone: rule === "auto" && (Chime.solo[modelData] ?? false)
            arrives: true
            able: false; foldable: false
            title: root.called(modelData)
            note: rule === "always" ? "Suena Plissé. Si la oyes dos veces, apaga el sonido en sus ajustes."
                : rule === "never" ? "Plissé no suena por ella."
                : alone ? "Suena por su cuenta, y Plissé no la dobla." : "Suena Plissé."
            lead: [
                IconImage { id: face; anchors.centerIn: parent; implicitSize: 28; source: Icons.app([row.modelData, row.title]); visible: source.toString() !== "" },
                Glyph { anchors.centerIn: parent; visible: !face.visible; name: "bell"; size: 20; color: Theme.ink2 }
            ]
            trailing: Choice {
                anchors.verticalCenter: parent.verticalCenter
                value: row.rule
                options: [{ value: "auto", label: "Automático" }, { value: "always", label: "Siempre" }, { value: "never", label: "Nunca" }]
                onPicked: v => Chime.choose(row.modelData, v)
            }
        }
    }
    T {
        role: "caption"
        text: (root.apps.length ? "" : "Aquí aparecerán las aplicaciones según te vayan avisando. ") + "A pantalla completa y con la sesión bloqueada no suena nada; al volver, una sola vez. En No molestar, solo los urgentes."
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        Layout.maximumWidth: 640
    }
}
