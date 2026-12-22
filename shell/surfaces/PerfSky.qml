// El cielo del libro: la cifra grande de lo elegido y un sol que sube con la temperatura del procesador.
import QtQuick
import qs.core
import qs.design

Item {
    id: root
    required property var owner
    property real arrival: 1
    readonly property var shown: owner.probe ? Perf.worth(Perf.chosen, owner.probe.value) : Perf.headline(Perf.chosen)

    // ------------------------------------------------ sol
    Item {
        id: sun
        // La temperatura de la gráfica cuando es ella la elegida; si no, la del procesador.
        readonly property bool other: Perf.chosen === "graphics" && (Perf.card?.temperature ?? 0) > 0
        readonly property real degrees: other ? Perf.card.temperature : Perf.temperature
        readonly property bool known: degrees > 0
        readonly property real heat: Math.max(0, Math.min(1, (degrees - 30) / 65))
        property real climb: known ? heat : 0
        Behavior on climb { Move { ms: 1600; curve: Motion.glide } }
        visible: known
        width: 132; height: 132
        x: root.width * 0.735 - width / 2
        y: (268 - 190 * climb) + (1 - root.arrival) * 210 - height / 2
        readonly property color fire: Theme.mix(Theme.mix(Theme.accent, Theme.raised, 0.35), Theme.warn, Math.max(0, climb - 0.62) * 2.2)
        Repeater {
            // Rayos: pliegues sueltos que se abren al salir.
            model: 32
            Rectangle {
                required property int index
                readonly property real reach: index % 2 ? 15 : 24
                x: 66 - width / 2; y: 66 - 78 - height
                width: 3; height: reach * Math.max(0, Math.min(1, root.arrival * 2 - 1 + 0.02 * (index % 4)))
                radius: 1.5
                color: sun.fire; opacity: index % 2 ? 0.45 : 0.75
                antialiasing: true
                transform: Rotation { origin.x: 1.5; origin.y: height + 78; angle: index * 11.25 }
            }
        }
        Sheet { anchors.fill: parent; radii: Qt.vector4d(66, 66, 66, 66); color: sun.fire; borderOpacity: 0; elevation: 0.12 }
        T { anchors.centerIn: parent; anchors.horizontalCenterOffset: 5; anchors.verticalCenterOffset: -7; role: "display"; size: 48; text: Math.round(sun.degrees) + "°"; color: Theme.dark ? Theme.ground : Theme.raised }
        T { anchors.horizontalCenter: parent.horizontalCenter; y: 82; role: "caption"; size: 13; text: sun.other ? "gráfica" : "procesador"; color: Theme.dark ? Theme.ground : Theme.raised }
    }

    // ------------------------------------------------ cifra
    Column {
        x: 236; y: 26
        spacing: 2
        Flip { role: "serif"; size: 31; weight: 340; italic: true; color: Theme.mix(Theme.ink2, Theme.accent, 0.4); text: root.owner.probe ? root.owner.names[Perf.chosen] + (root.owner.probe.seconds > 0 ? `, hace ${root.owner.probe.seconds} s` : ", ahora") : root.owner.names[Perf.chosen] }
        Row {
            spacing: 12
            T { id: figure; role: "display"; size: 164; text: root.shown.value; color: Theme.ink; font.features: ({ "tnum": 1 }) }
            T { anchors.baseline: figure.baseline; role: "serif"; size: 50; weight: 300; text: root.shown.unit; color: Theme.ink2 }
        }
    }
}
