// Una salida o un micrófono. Pulsarlo lo pone en uso; su flecha enseña conectores y modo de la tarjeta.
import QtQuick
import qs.core
import qs.design

Fold {
    id: root
    property var node: null             // null: una tarjeta que ahora no da sonido
    property var card: Sound.card(node)
    property bool used: false
    readonly property var port: Sound.port(node)
    readonly property var ports: Sound.facts.nodes[node?.id]?.ports ?? []
    readonly property var modes: card?.modes ?? []
    arrives: true
    split: node !== null
    foldable: ports.length > 1 || modes.length > 1
    lit: used
    icon: node ? Sound.icon(node) : "speaker"
    title: node ? Sound.name(node) : card?.name ?? ""
    note: node === null ? (modes.find(m => m.index === card.mode)?.off ? "Tarjeta apagada. Despliégala para elegir un modo." : "Con su modo actual no aparece aquí. Despliégala para cambiarlo.")
        : (used ? "En uso" : "Pulsa para usarlo") + (port ? ` · ${port.name}` + (port.plugged ? "" : ", sin enchufar") : "")
    noteColor: used ? Theme.good : Theme.ink3
    onPressed: node ? (used ? (foldable && unfold()) : Sound.choose(node)) : unfold()
    trailing: T {
        visible: root.node !== null
        anchors.verticalCenter: parent.verticalCenter
        role: "serif"; size: 18; color: root.used ? Theme.ink : Theme.ink3
        text: root.node?.audio.muted ? "silencio" : Math.round(Audio.level(root.node?.audio) * 100)
        font.italic: root.node?.audio.muted ?? false
    }
    Column {
        width: parent.width; spacing: 12
        T { visible: root.ports.length > 1; role: "label"; text: "Conector" }
        Options {
            visible: root.ports.length > 1
            width: parent.width; live: root.open
            value: root.port?.index
            options: root.ports.map(p => ({ value: p.index, label: p.name, note: p.plugged ? "" : "Sin enchufar" }))
            onPicked: v => Sound.setPort(root.node, v)
        }
        T { visible: root.modes.length > 1; role: "label"; text: "Modo de la tarjeta" }
        Options {
            visible: root.modes.length > 1
            width: parent.width; live: root.open
            value: root.card?.mode
            options: root.modes.map(m => ({ value: m.index, label: m.off ? "Apagada" : m.name }))
            onPicked: v => Sound.mode(root.card, v)
        }
        T { visible: root.modes.length > 1; width: parent.width; role: "caption"; wrapMode: Text.WordWrap; text: "El modo vale para toda la tarjeta: cambiarlo puede quitar o añadir salidas y micrófonos." }
    }
}
