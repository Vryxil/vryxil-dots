// Una aplicación que suena o que escucha: su volumen, y por dónde sale.
import QtQuick
import Quickshell.Widgets
import qs.core
import qs.design

Fold {
    id: root
    property var node
    readonly property var facts: node?.properties ?? ({})
    readonly property string app: facts["application.name"] || Sound.name(node) || "Aplicación"
    readonly property string binary: facts["application.process.binary"] ?? ""
    readonly property var places: node?.isSink ? Sound.sinks : Sound.sources
    readonly property string target: Sound.facts.nodes[node?.id]?.target ?? ""
    readonly property real volume: Audio.level(node?.audio)
    readonly property bool known: (node?.audio.volumes?.length ?? 0) > 0       // aún sin conectar, no tiene volumen
    readonly property bool off: (node?.audio.muted ?? false) || Math.round(volume * 100) <= 0
    arrives: true
    foldable: places.length > 1
    title: app
    note: [facts["media.name"], target ? `por ${Sound.name(places.find(p => p.name === target)) || target}` : ""].filter(s => s && s !== app).join(" · ")
    onPressed: if (foldable) unfold()
    lead: [
        IconImage { id: face; anchors.centerIn: parent; implicitSize: 28; source: Icons.app([root.facts["application.id"], root.binary, root.facts["application.icon-name"], root.app]); visible: source.toString() !== "" },
        Glyph { anchors.centerIn: parent; visible: !face.visible; name: root.node?.isSink ? "music" : "mic"; size: 20; color: Theme.ink2 }
    ]
    trailing: [
        Button {
            visible: root.known
            anchors.verticalCenter: parent.verticalCenter
            kind: "quiet"; implicitHeight: 34
            icon: root.node?.isSink ? (root.off ? "mute" : "volume") : root.off ? "mic-off" : "mic"
            onClicked: Audio.flip(root.node.audio, root.off, 0.5)
        },
        Pleats {
            shy: true
            visible: root.known
            anchors.verticalCenter: parent.verticalCenter
            width: 190; count: 20; value: root.volume
            color: root.off ? Theme.ink3 : Theme.accent
            onMoved: v => Audio.setLevel(root.node.audio, v)
        },
        T { anchors.verticalCenter: parent.verticalCenter; width: 36; horizontalAlignment: Text.AlignRight; role: "serif"; size: 18; text: root.known ? Math.round(root.volume * 100) : "–" }
    ]
    Column {
        width: parent.width; spacing: 12
        T { role: "label"; text: root.node?.isSink ? "Por dónde suena" : "Qué micrófono escucha" }
        Options {
            width: parent.width; live: root.open
            value: root.target || "auto"
            options: [{ value: "auto", label: "La que esté en uso", note: root.node?.isSink ? "Sigue a la pestaña Salida" : "Sigue a la pestaña Micrófono", icon: "repeat" }, ...root.places.map(p => ({ value: p.name, label: Sound.name(p), icon: Sound.icon(p) }))]
            onPicked: v => Sound.move(root.node, v)
        }
    }
}
