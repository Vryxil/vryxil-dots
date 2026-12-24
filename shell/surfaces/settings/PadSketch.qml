// Un touchpad y la hoja que mueve: enseña lo elegido con un solo gesto. Un clic lo repite.
import QtQuick
import qs.core
import qs.design

Item {
    id: root
    property bool edge
    property bool natural
    implicitWidth: 304
    implicitHeight: 124
    property real side: edge ? 1 : 0
    Behavior on side { Move { ms: 460; curve: Motion.swing } }
    property real swipe: 0              // recorrido de los dedos, de abajo arriba
    readonly property real strip: 22

    onEdgeChanged: show.restart()
    onNaturalChanged: show.restart()
    SequentialAnimation {
        id: show
        running: true
        PauseAnimation { duration: Motion.d(320) }
        Move { target: root; property: "swipe"; from: 0; to: 1; ms: 900; curve: Motion.glide }
        PauseAnimation { duration: Motion.d(240) }
        Move { target: root; property: "swipe"; to: 0; ms: 520; curve: Motion.glide }
    }

    Sheet {
        id: pad
        width: 192
        height: parent.height
        color: Theme.sunken
        radius: 12
        petal: 30
        // Las dos franjas que desplazan: la derecha, arriba y abajo; la de abajo, a los lados.
        component Strip: Rectangle { color: Theme.bloom; opacity: root.side; visible: opacity > 0.01; radius: 6 }
        Strip { x: pad.width - root.strip - 5; y: 5; width: root.strip; height: pad.height - root.strip - 14 }
        Strip { x: 5; y: pad.height - root.strip - 5; width: pad.width - root.strip - 14; height: root.strip }

        component Finger: Rectangle {
            width: 18
            height: 18
            radius: 9
            color: Theme.accent
            y: 78 - 58 * root.swipe
        }
        Finger { x: 74 + (pad.width - root.strip / 2 - 5 - 9 - 74) * root.side }
        Finger { x: 100; opacity: 1 - root.side; visible: opacity > 0.01 }
    }
    Sheet {
        x: 212
        width: 92
        height: parent.height
        radius: 8
        petal: 24
        color: Theme.raised
        Item {
            anchors { fill: parent; margins: 12 }
            clip: true
            Column {
                y: -34 + (root.natural ? -30 : 30) * root.swipe
                spacing: 9
                Repeater {
                    model: 16
                    Rectangle {
                        required property int index
                        width: [68, 54, 62, 34][index % 4]
                        height: 4
                        radius: 2
                        color: index % 8 === 0 ? Theme.accent : Theme.ink3
                        opacity: index % 8 === 0 ? 0.9 : 0.45
                    }
                }
            }
        }
    }
    Tap { onClicked: show.restart() }
}
