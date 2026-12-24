// Los detalles del nicho elegido. Al cambiar, la hoja se pliega y se abre con lo nuevo.
import QtQuick
import qs.core
import qs.design

Item {
    id: root
    property string shown: Perf.chosen
    property real turn: 1
    Connections {
        target: Perf
        function onChosenChanged(): void { Motion.none ? root.shown = Perf.chosen : flip.restart(); }
    }
    SequentialAnimation {
        id: flip
        Move { target: root; property: "turn"; to: 0; ms: 190; curve: Motion.gather }
        ScriptAction { script: root.shown = Perf.chosen }
        Move { target: root; property: "turn"; to: 1; ms: 420; curve: Motion.steady }
    }

    // Medida con su nombre, sus pliegues y su cifra.
    component Gauge: Item {
        id: gauge
        property string name
        property string figure
        property real value
        property color tone: Theme.accent
        width: parent.width; height: 34
        T { role: "caption"; width: parent.width * 0.5; text: gauge.name }
        T { anchors.right: parent.right; role: "mono"; size: 12; color: Theme.ink2; text: gauge.figure }
        Item {
            y: 21; width: parent.width; height: 8
            Rectangle { anchors.fill: parent; radius: 4; color: Theme.sunken }
            Rectangle { width: Math.max(height, parent.width * Math.min(1, gauge.value)); height: parent.height; radius: 4; color: gauge.tone }
        }
    }
    // Qué aplicaciones tiran más de este recurso.
    component Programs: Column {
        id: programs
        property string kind
        property string title
        readonly property var items: Perf.details?.programs?.[kind] ?? []
        property string empty
        readonly property real most: Math.max(kind === "cpu" ? 4 : 1, ...items.map(i => i.value))
        spacing: 5
        T { role: "caption"; text: programs.title }
        T { visible: text !== "" && !programs.items.length; role: "body"; color: Theme.ink2; text: programs.empty; topPadding: 3 }
        Repeater {
            model: 4
            Item {
                id: line
                required property int index
                readonly property var item: programs.items[index] ?? null
                visible: item !== null
                width: programs.width; height: 21
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; radius: 1; color: Theme.sunken }
                Rectangle { anchors.bottom: parent.bottom; width: Math.max(3, parent.width * (line.item?.value ?? 0) / programs.most); height: 2; radius: 1; color: line.index ? Theme.mix(Theme.accent, Theme.raised, 0.4) : Theme.accent }
                T { width: parent.width - 74; role: "label"; size: 12; font.italic: line.item?.name === ""; text: line.item ? line.item.name || "el sistema" : "" }
                T { anchors.right: parent.right; role: "mono"; size: 12; color: Theme.ink2; text: !line.item ? "" : programs.kind === "cpu" ? Perf.num(line.item.value, line.item.value < 10 ? 1 : 0) + " %" : programs.kind === "disk" ? Perf.amount(line.item.value) : Perf.ram(line.item.value) }
            }
        }
    }
    component Title: Column {
        property string text
        property var facts: []
        property real heat: -1
        spacing: 3
        T { width: parent.width; role: "serif"; size: 23; text: parent.text; wrapMode: Text.WordWrap; maximumLineCount: 2; lineHeight: 0.95 }
        Repeater {
            model: parent.facts.filter(f => f)
            T { required property string modelData; width: parent.width; role: "caption"; text: modelData; wrapMode: Text.WordWrap; maximumLineCount: 2 }
        }
        Row {
            visible: parent.heat > 0
            spacing: 5; topPadding: 3
            Rectangle { anchors.verticalCenter: heat.verticalCenter; width: 7; height: 7; radius: 3.5; color: parent.parent.heat > 85 ? Theme.bad : parent.parent.heat > 72 ? Theme.warn : Theme.good }
            T { id: heat; role: "caption"; color: Theme.ink2; text: Math.round(parent.parent.heat) + "°" + (parent.parent.heat > 85 ? ", muy caliente" : parent.parent.heat > 72 ? ", caliente" : "") }
        }
    }
    component Rate: Column {
        property string name
        property string figure
        property string icon
        spacing: 0
        Row { spacing: 6; Glyph { name: parent.parent.icon; size: 14; color: Theme.accent; anchors.verticalCenter: parent.verticalCenter } T { role: "caption"; text: parent.parent.name } }
        T { role: "display"; size: 38; text: parent.figure; font.features: ({ "tnum": 1 }) }
    }

    readonly property real third: 262
    readonly property real gap: 48
    readonly property real middle: width - 60 - third * 2 - gap * 2

    Component {
        id: cpu
        Item {
            readonly property var f: Perf.details?.cpu ?? null
            Title {
                width: root.third
                text: parent.f?.name ?? "Procesador"
                facts: { const f = parent.f; return f ? [f.cores === f.threads ? `${f.cores} núcleos` : `${f.cores} núcleos, ${f.threads} hilos`, [f.frequency ? Perf.num(f.frequency / 1000, 1) + " GHz" : "", f.load !== null ? "carga " + Perf.num(f.load, 1) : ""].filter(x => x).join(" · ")] : []; }
                heat: parent.f?.temperature ?? -1
            }
            // Un arco por hilo: se ve si el trabajo está repartido o cargado en uno.
            Row {
                id: threads
                x: root.third + root.gap; width: root.middle; height: 116
                readonly property real pitch: width / Math.max(1, Perf.each.length)
                Repeater {
                    model: Perf.each.length
                    Item {
                        id: thread
                        required property int index
                        readonly property real use: Perf.each[index] ?? 0
                        width: threads.pitch; height: threads.height
                        readonly property real slim: Math.min(34, threads.pitch - (threads.pitch > 12 ? 5 : 2))
                        Rectangle { x: (parent.width - width) / 2; width: thread.slim; height: parent.height; topLeftRadius: width / 2; topRightRadius: width / 2; bottomLeftRadius: 3; bottomRightRadius: 3; color: Theme.sunken }
                        Item {
                            x: (parent.width - width) / 2; width: thread.slim; anchors.bottom: parent.bottom; height: 3 + (parent.height - 3) * thread.use; clip: true
                            Rectangle { width: parent.width; height: thread.height; anchors.bottom: parent.bottom; topLeftRadius: width / 2; topRightRadius: width / 2; bottomLeftRadius: 3; bottomRightRadius: 3; color: thread.index % 2 ? Theme.accent : Theme.mix(Theme.accent, Theme.raised, 0.2) }
                        }
                    }
                }
            }
            Programs { anchors.right: parent.right; width: root.third; kind: "cpu"; title: "Lo que más trabaja" }
        }
    }
    Component {
        id: memory
        Item {
            readonly property var m: Perf.memory
            Title { width: root.third; text: `${Perf.ram(parent.m.used)} de ${Perf.ram(parent.m.total)}`; facts: ["en uso ahora mismo", `${Perf.ram(parent.m.cache)} de caché, que se libera sola`] }
            Column {
                x: root.third + root.gap; width: root.middle; spacing: 16; topPadding: 4
                Gauge { name: "En uso"; value: Perf.memory.used / Math.max(1, Perf.memory.total); figure: Perf.num(100 * Perf.memory.used / Math.max(1, Perf.memory.total), 0) + " %" }
                Gauge { name: "Intercambio"; visible: Perf.memory.swapTotal > 0; tone: Theme.second; value: Perf.memory.swapUsed / Math.max(1, Perf.memory.swapTotal); figure: `${Perf.ram(Perf.memory.swapUsed)} de ${Perf.ram(Perf.memory.swapTotal)}` }
                T { visible: Perf.memory.swapTotal <= 0; role: "caption"; text: "Sin memoria de intercambio." }
            }
            Programs { anchors.right: parent.right; width: root.third; kind: "memory"; title: "Lo que más ocupa" }
        }
    }
    Component {
        id: graphics
        Item {
            readonly property var g: Perf.card
            readonly property var others: (Perf.details?.graphics ?? []).slice(1)
            Title {
                width: root.third
                text: parent.g?.name ?? (Perf.details ? "Sin gráfica que medir" : "Mirando…")
                facts: { const g = parent.g; return !g ? [Perf.details ? "Ningún controlador de este equipo publica su uso." : ""] : g.asleep ? ["Dormida para ahorrar batería. Preguntarle la despertaría."] : [[g.frequency ? Perf.num(g.frequency, 0) + " MHz" : "", g.watts ? Perf.num(g.watts, 0) + " W" : ""].filter(x => x).join(" · "), g.use === null ? "Este controlador no publica su uso." : ""]; }
                heat: parent.g?.temperature ?? -1
            }
            Column {
                x: root.third + root.gap; width: root.middle; spacing: 16; topPadding: 4
                Gauge { visible: Perf.cardReads; name: "Uso"; value: (Perf.card?.use ?? 0) / 100; figure: Perf.num(Perf.card?.use ?? 0, 0) + " %" }
                Gauge { visible: (Perf.card?.memoryTotal ?? 0) > 0; tone: Theme.second; name: "Memoria de vídeo"; value: (Perf.card?.memoryUsed ?? 0) / Math.max(1, Perf.card?.memoryTotal ?? 1); figure: `${Perf.ram(Perf.card?.memoryUsed ?? 0)} de ${Perf.ram(Perf.card?.memoryTotal ?? 0)}` }
            }
            Column {
                anchors.right: parent.right; width: root.third; spacing: 4
                visible: parent.others.length > 0
                T { role: "caption"; text: "También en este equipo" }
                Repeater {
                    model: parent.parent.others
                    T { required property var modelData; width: root.third; role: "label"; size: 12; text: modelData.name + (modelData.asleep ? ", dormida" : modelData.use !== null ? `, ${Math.round(modelData.use)} %` : "") }
                }
            }
        }
    }
    Component {
        id: disk
        Item {
            Rate { name: "Lee"; icon: "up"; figure: Perf.speed(Perf.disk.read) }
            Rate { y: 58; name: "Escribe"; icon: "down"; figure: Perf.speed(Perf.disk.write) }
            Programs { anchors.right: parent.right; width: root.third; kind: "disk"; title: "Quién lo usa, desde que abriste"; empty: "Nadie lo ha usado." }
            Grid {
                x: root.third + root.gap; width: root.middle; columns: count > 2 ? 2 : 1; columnSpacing: 34; rowSpacing: 16; topPadding: 4
                readonly property int count: Perf.details?.places?.length ?? 0
                Repeater {
                    model: Perf.details?.places ?? []
                    Item {
                        required property var modelData
                        width: (parent.width - (parent.columns - 1) * 34) / parent.columns; height: 34
                        readonly property real full: modelData.used / modelData.total
                        Gauge { name: parent.modelData.path === "/" ? "Sistema" : parent.modelData.path; value: parent.full; tone: value > 0.92 ? Theme.warn : Theme.accent; figure: `${Perf.size(parent.modelData.total - parent.modelData.used)} libres` }
                    }
                }
            }
        }
    }
    Component {
        id: network
        Item {
            Rate { name: "Baja"; icon: "down"; figure: Perf.speed(Perf.network.down) }
            Rate { x: 196; name: "Sube"; icon: "up"; figure: Perf.speed(Perf.network.up) }
            Facts { anchors.right: parent.right; width: parent.width - 420; rows: [["Conexión", Net.connected ? Net.name + (Perf.details?.interface ? ` (${Perf.details.interface})` : "") : Perf.details?.interface || "Sin conexión"], ["Desde que encendiste", `${Perf.size(Perf.network.received)} bajados, ${Perf.size(Perf.network.sent)} subidos`]] }
        }
    }
    readonly property var pages: ({ cpu: cpu, memory: memory, graphics: graphics, disk: disk, network: network })

    Pleat {
        id: page
        anchors.fill: parent
        progress: root.turn
        folds: 3
        Sheet { anchors.fill: parent; visible: page.folding; color: Theme.raised; borderOpacity: 0; radii: Qt.vector4d(14, 14, 58, 14) }
        Loader { x: 30; y: 22; width: root.width - 60; height: root.height - 40; sourceComponent: root.pages[root.shown] }
    }
}
