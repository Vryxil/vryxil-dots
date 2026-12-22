// La solapa del libro: cinco pliegues con lo que hay detrás de cada sierra. El elegido se despliega.
import QtQuick
import qs.core
import qs.design

Row {
    id: root
    required property var owner
    readonly property real spine: 112
    readonly property real room: width - spine * owner.kinds.length

    // Medida con su nombre, sus pliegues y su cifra.
    component Gauge: Item {
        id: gauge
        property string name
        property string figure
        property real value
        property color tone: Theme.accent
        width: parent.width; height: 34
        T { role: "caption"; width: 130; text: gauge.name }
        T { anchors.right: parent.right; role: "mono"; size: 12; color: Theme.ink2; text: gauge.figure }
        Pleats { y: 17; width: parent.width; implicitHeight: 14; height: 14; count: Math.floor(width / 9); value: gauge.value; interactive: false; color: gauge.tone; Behavior on value { Move { ms: 620 } } }
    }
    // Qué aplicaciones tiran más de este recurso.
    component Programs: Column {
        id: programs
        property string kind
        property string title
        readonly property var items: Perf.details?.programs?.[kind] ?? []
        readonly property real most: Math.max(kind === "cpu" ? 4 : 1, ...items.map(i => i.value))
        spacing: 7
        T { role: "caption"; text: programs.title; bottomPadding: 1 }
        Repeater {
            model: 4
            Item {
                id: line
                required property int index
                readonly property var item: programs.items[index] ?? null
                width: programs.width; height: 23
                opacity: item ? 1 : 0
                Behavior on opacity { Move { ms: 320 } }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: Math.max(3, parent.width * (line.item?.value ?? 0) / programs.most); height: 3; radius: 1.5
                    color: line.index ? Theme.mix(Theme.accent, Theme.paper, 0.45) : Theme.accent
                    Behavior on width { Move { ms: 620 } }
                }
                T { width: parent.width - 74; role: "label"; size: 12; text: line.item?.name ?? ""; color: Theme.ink }
                T { anchors.right: parent.right; role: "mono"; size: 12; color: Theme.ink2; text: !line.item ? "" : programs.kind === "cpu" ? Perf.num(line.item.value, line.item.value < 10 ? 1 : 0) + " %" : Perf.ram(line.item.value) }
            }
        }
    }
    component Title: Column {
        property string text
        property var facts: []
        width: parent.width; spacing: 1
        T { width: parent.width; role: "serif"; size: 20; text: parent.text }
        T { width: parent.width; role: "caption"; text: parent.facts.filter(f => f).join("  ·  ") }
    }
    component Rate: Column {
        property string name
        property string figure
        property string icon
        spacing: 2
        Row { spacing: 6; Glyph { name: parent.parent.icon; size: 14; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter } T { role: "caption"; text: parent.parent.name } }
        T { role: "display"; size: 34; text: parent.figure; font.features: ({ "tnum": 1 }) }
    }

    Component {
        id: cpu
        Item {
            readonly property var facts: Perf.details?.cpu ?? null
            Column {
                width: parent.width - 212; spacing: 13
                Title {
                    text: parent.parent.facts?.name ?? "Procesador"
                    facts: { const f = parent.parent.facts; return f ? [f.cores === f.threads ? `${f.cores} núcleos` : `${f.cores} núcleos, ${f.threads} hilos`, f.frequency ? Perf.num(f.frequency / 1000, 1) + " GHz" : "", f.load !== null ? "carga " + Perf.num(f.load, 1) : ""] : []; }
                }
                // Un pliegue por hilo: se ve si el trabajo está repartido o cargado en uno.
                Row {
                    id: threads
                    width: parent.width - 18; height: 92
                    readonly property real pitch: width / Math.max(1, Perf.each.length)
                    Repeater {
                        model: Perf.each.length
                        Item {
                            id: thread
                            required property int index
                            property real use: Perf.each[index] ?? 0
                            Behavior on use { Move { ms: 760 } }
                            width: threads.pitch; height: threads.height
                            readonly property real slim: Math.min(30, threads.pitch - (threads.pitch > 9 ? 4 : 1.5))
                            Sheet { visible: threads.pitch > 9; width: thread.slim; height: parent.height; radii: Qt.vector4d(width / 2, width / 2, 3, 3); color: Theme.sunken; borderOpacity: 0.35 }
                            Item {
                                width: thread.slim; anchors.bottom: parent.bottom; height: 3 + (parent.height - 3) * thread.use; clip: true
                                Sheet { width: parent.width; height: thread.height; anchors.bottom: parent.bottom; radii: Qt.vector4d(width / 2, width / 2, 3, 3); borderOpacity: 0; color: thread.index % 2 ? Theme.accent : Theme.mix(Theme.accent, Theme.paper, 0.2) }
                            }
                        }
                    }
                }
            }
            Programs { anchors.right: parent.right; width: 190; kind: "cpu"; title: "Lo que más trabaja" }
        }
    }
    Component {
        id: memory
        Item {
            readonly property var m: Perf.memory
            Column {
                width: parent.width - 212; spacing: 13
                Title { text: `${Perf.ram(parent.parent.m.used)} de ${Perf.ram(parent.parent.m.total)}`; facts: [`${Perf.ram(parent.parent.m.cache)} de caché, que se libera sola`] }
                Column {
                    width: parent.width - 18; spacing: 12
                    Gauge { name: "En uso"; value: Perf.memory.used / Math.max(1, Perf.memory.total); figure: Perf.num(100 * Perf.memory.used / Math.max(1, Perf.memory.total), 0) + " %" }
                    Gauge { name: "Intercambio"; visible: Perf.memory.swapTotal > 0; tone: Theme.second; value: Perf.memory.swapUsed / Math.max(1, Perf.memory.swapTotal); figure: `${Perf.ram(Perf.memory.swapUsed)} de ${Perf.ram(Perf.memory.swapTotal)}` }
                    T { visible: Perf.memory.swapTotal <= 0; role: "caption"; text: "Sin memoria de intercambio." }
                }
            }
            Programs { anchors.right: parent.right; width: 190; kind: "memory"; title: "Lo que más ocupa" }
        }
    }
    Component {
        id: graphics
        Column {
            readonly property var g: Perf.card
            readonly property var others: (Perf.details?.graphics ?? []).slice(1)
            spacing: 13
            Title {
                text: parent.g?.name ?? (Perf.details ? "Sin gráfica que medir" : "Mirando…")
                facts: { const g = parent.g; return !g ? [Perf.details ? "Ningún controlador de este equipo publica su uso." : ""] : g.asleep ? ["Dormida para ahorrar batería. Preguntarle la despertaría."] : [g.temperature ? Math.round(g.temperature) + "°" : "", g.frequency ? Perf.num(g.frequency, 0) + " MHz" : "", g.watts ? Perf.num(g.watts, 0) + " W" : "", g.use === null ? "este controlador no publica su uso" : ""]; }
            }
            Column {
                width: parent.width; spacing: 12
                Gauge { visible: (parent.parent.g?.use ?? null) !== null; name: "Uso"; value: (parent.parent.g?.use ?? 0) / 100; figure: Perf.num(parent.parent.g?.use ?? 0, 0) + " %" }
                Gauge { visible: (parent.parent.g?.memoryTotal ?? 0) > 0; tone: Theme.second; name: "Memoria de vídeo"; value: (parent.parent.g?.memoryUsed ?? 0) / Math.max(1, parent.parent.g?.memoryTotal ?? 1); figure: `${Perf.ram(parent.parent.g?.memoryUsed ?? 0)} de ${Perf.ram(parent.parent.g?.memoryTotal ?? 0)}` }
            }
            T { visible: parent.others.length > 0; width: parent.width; role: "caption"; text: "También: " + parent.others.map(o => o.name + (o.asleep ? ", dormida" : o.use !== null ? `, ${Math.round(o.use)} %` : "")).join(" · ") }
        }
    }
    Component {
        id: disk
        Item {
            Column {
                width: 190; spacing: 15
                Rate { name: "Lee"; icon: "up"; figure: Perf.speed(Perf.disk.read) }
                Rate { name: "Escribe"; icon: "down"; figure: Perf.speed(Perf.disk.write) }
            }
            Column {
                anchors.right: parent.right; width: parent.width - 210; spacing: 7
                Repeater {
                    model: Perf.details?.places ?? []
                    Gauge { required property var modelData; name: modelData.path === "/" ? "Sistema" : modelData.path; value: modelData.used / modelData.total; tone: value > 0.92 ? Theme.warn : Theme.accent; figure: `${Perf.size(modelData.total - modelData.used)} libres de ${Perf.size(modelData.total)}` }
                }
            }
        }
    }
    Component {
        id: network
        Item {
            Row {
                spacing: 56
                Rate { name: "Baja"; icon: "down"; figure: Perf.speed(Perf.network.down) }
                Rate { name: "Sube"; icon: "up"; figure: Perf.speed(Perf.network.up) }
            }
            Column {
                y: 78; width: parent.width; spacing: 8
                Rectangle { width: parent.width; height: 1; color: Theme.line }
                Facts { width: parent.width; rows: [["Conexión", Net.connected ? Net.name + (Perf.details?.interface ? ` (${Perf.details.interface})` : "") : Perf.details?.interface || "Sin conexión"], ["Desde que encendiste", `${Perf.size(Perf.network.received)} bajados, ${Perf.size(Perf.network.sent)} subidos`]] }
            }
        }
    }
    readonly property var pages: ({ cpu: cpu, memory: memory, graphics: graphics, disk: disk, network: network })

    Repeater {
        id: leaves
        model: root.owner.kinds
        Item {
            id: leaf
            required property string modelData
            required property int index
            readonly property bool on: Perf.chosen === modelData
            readonly property var head: Perf.headline(modelData)
            property real open: on ? 1 : 0
            Behavior on open { Move { ms: 620; curve: Motion.glide } }
            readonly property real total: { let sum = 0; for (let i = 0; i < leaves.count; i++) sum += leaves.itemAt(i)?.open ?? 0; return sum; }
            width: root.spine + (total > 0 ? root.room * open / total : 0)
            height: root.height
            clip: true
            // Valle y cresta alternos, como en Ajustes: el papel plegado se lee por la luz.
            Rectangle {
                width: root.spine; height: parent.height - 1
                bottomLeftRadius: leaf.index === 0 ? 15 : 0
                bottomRightRadius: leaf.index === root.owner.kinds.length - 1 && !leaf.on ? 62 : 0
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: leaf.on ? Theme.bloom : Theme.alpha(leaf.index % 2 ? Theme.raised : Theme.shadow, leaf.index % 2 ? 0.95 : Theme.dark ? 0.42 : 0.08) }
                    GradientStop { position: 1; color: leaf.on ? Theme.mix(Theme.bloom, Theme.paper, 0.35) : Theme.alpha(leaf.index % 2 ? Theme.raised : Theme.shadow, leaf.index % 2 ? 0.2 : 0) }
                }
            }
            Rectangle { width: root.spine; height: parent.height - 1; color: Theme.raised; opacity: tap.hovered && !leaf.on ? 0.7 : 0; visible: opacity > 0; bottomLeftRadius: leaf.index === 0 ? 15 : 0; bottomRightRadius: leaf.index === root.owner.kinds.length - 1 ? 62 : 0; Behavior on opacity { Move { ms: 220 } } }
            Item {
                width: root.spine; height: parent.height
                Glyph { x: 20; y: 26; name: root.owner.icons[leaf.modelData]; size: 21; color: leaf.on ? Theme.bloomInk : tap.hovered ? Theme.ink : Theme.ink3 }
                T { x: 20; y: 104; width: 86; role: "label"; size: 13; text: root.owner.names[leaf.modelData]; color: leaf.on ? Theme.bloomInk : Theme.ink2 }
                Row {
                    x: 19; y: 122; spacing: 3
                    T { id: value; role: "display"; size: 37; text: leaf.head.value; color: leaf.on ? Theme.bloomInk : Theme.ink; font.features: ({ "tnum": 1 }) }
                    T { anchors.baseline: value.baseline; role: "caption"; size: 11; text: leaf.head.unit; color: leaf.on ? Theme.bloomInk : Theme.ink3 }
                }
                Tap { id: tap; onClicked: root.owner.choose(leaf.modelData) }
            }
            Pleat {
                x: root.spine; width: root.room; height: parent.height
                progress: leaf.open
                vertical: false; folds: 3; strength: 0.6
                Loader { x: 26; y: 22; width: root.room - 54; height: parent.height - 40; active: leaf.open > 0.001; sourceComponent: root.pages[leaf.modelData] }
            }
        }
    }
}
