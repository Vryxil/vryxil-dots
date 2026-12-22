// Portada en arco. Al cambiar, la anterior gira sobre su quicio como una puerta y deja ver la nueva.
// Sin imagen queda una hoja de color con una nota.
import QtQuick
import qs.core

Item {
    id: root
    property string source
    property int decode: 640
    property int direction: 1           // 1: se abre desde la derecha; -1: desde la izquierda
    property real foot: 8               // radio de las esquinas de abajo
    readonly property vector4d radii: Qt.vector4d(width / 2, width / 2, foot, foot)
    property bool firstInFront: true
    readonly property Item front: firstInFront ? a : b
    readonly property Item behind: firstInFront ? b : a
    property real turn: 0

    onSourceChanged: {
        anim.stop();
        turn = 0;
        if (source === front.path)
            return;
        behind.path = source;
        behind.settle();
    }
    Component.onCompleted: { front.path = source; }

    SequentialAnimation {
        id: anim
        Move { target: root; property: "turn"; from: 0; to: 1; ms: 760; curve: Motion.glide }
        ScriptAction { script: { root.firstInFront = !root.firstInFront; root.turn = 0; root.behind.path = ""; } }
    }

    component Leaf: Item {
        id: leaf
        property string path
        readonly property bool on: root.front === leaf
        readonly property bool settled: path === "" || image.status === Image.Ready || image.status === Image.Error
        // La puerta espera a que la portada nueva esté lista: nunca se abre a un hueco.
        function settle(): void { if (!on && settled && path === root.source && path !== root.front.path && !anim.running) anim.start(); }
        onSettledChanged: settle()
        anchors.fill: parent
        visible: on || anim.running
        z: on ? 1 : 0
        opacity: on ? 1 - Math.max(0, root.turn - 0.8) * 5 : 1
        transform: Rotation {
            origin.x: root.direction > 0 ? 0 : leaf.width
            origin.y: leaf.height / 2
            axis { x: 0; y: 1; z: 0 }
            angle: leaf.on && Motion.full ? (root.direction > 0 ? 92 : -92) * root.turn : 0
        }
        Sheet {
            anchors.fill: parent
            visible: !image.ready
            radii: root.radii
            color: Theme.bloom
            borderOpacity: 0.3
            Glyph { anchors.centerIn: parent; name: "music"; size: root.width * (root.width > 100 ? 0.26 : 0.42); stroke: root.width > 100 ? 0.75 : 1.4; color: Theme.bloomInk }
        }
        Masked { id: image; anchors.fill: parent; decode: root.decode; source: leaf.path; radii: root.radii }
        // Al girar pierde la luz.
        Sheet { anchors.fill: parent; visible: leaf.on && root.turn > 0; radii: root.radii; color: Theme.shadow; borderOpacity: 0; opacity: 0.5 * root.turn }
    }
    Leaf { id: a }
    Leaf { id: b }
}
