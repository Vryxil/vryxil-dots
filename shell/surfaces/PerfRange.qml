// Una sierra de papel: el uso de un recurso en los dos últimos minutos, recortado y puesto en pie.
import QtQuick
import qs.core
import qs.design

Item {
    id: root
    required property var owner             // la escena: cámara y ritmo
    property string kind
    property int row: 0                     // 0 al fondo … 4 delante
    property real rise: 1                   // 0 tumbada, 1 en pie (apertura)
    readonly property bool on: Perf.chosen === kind
    readonly property bool hot: over.containsMouse
    width: 880; height: 170
    x: 0; y: 0

    // Al elegirla se tumba, resbala hasta su sitio y vuelve a levantarse.
    property real place: row
    Behavior on place { Move { ms: 620; curve: Motion.glide } }
    property real lift: 1
    onOnChanged: if (on && Motion.full && rise > 0.9) stand.restart()
    SequentialAnimation {
        id: stand
        Move { target: root; property: "lift"; to: 0.02; ms: 240; curve: Motion.fold }
        PauseAnimation { duration: Motion.d(150) }
        Move { target: root; property: "lift"; to: 1; ms: 680; curve: Motion.swing }
    }
    property real tall: on ? 158 : 112
    Behavior on tall { Move { ms: 620 } }
    property real lit: on ? 1 : 0
    Behavior on lit { Move { ms: 480 } }

    readonly property real away: 84 + (4 - place) * 68                  // fondo en la página
    readonly property real angle: Math.max(0, rise * lift) * (hot && !on ? 82 : 87) * Math.PI / 180
    readonly property real grown: Math.max(0, Math.min(1, rise * lift * 2.2))     // plegada en el papel hasta que le toca
    z: -away / 100

    readonly property var story: Perf.past[kind]
    function block(i: int): matrix4x4 { const s = story; return Qt.matrix4x4(s[i], s[i + 4], s[i + 8], s[i + 12], s[i + 1], s[i + 5], s[i + 9], s[i + 13], s[i + 2], s[i + 6], s[i + 10], s[i + 14], s[i + 3], s[i + 7], s[i + 11], s[i + 15]); }
    // Las cuatro matrices llevan la historia al sombreador: 16 lecturas cada una, por columnas.
    readonly property matrix4x4 one: block(0)
    readonly property matrix4x4 two: block(16)
    readonly property matrix4x4 three: block(32)
    readonly property matrix4x4 four: block(48)
    readonly property color sky: Theme.mix(Theme.paper, Theme.bloom, Theme.dark ? 0.3 : 0.42)

    component Paper: ShaderEffect {
        readonly property matrix4x4 a: root.one
        readonly property matrix4x4 b: root.two
        readonly property matrix4x4 c: root.three
        readonly property matrix4x4 d: root.four
        readonly property vector2d size: Qt.vector2d(width, height)
        property color tint
        property color crest: "transparent"
        property real soft: 0
        readonly property real slide: root.owner.slide
        readonly property real amp: root.tall
        readonly property real base: 7
        readonly property real parity: root.owner.parity
        readonly property real relief: Theme.dark ? 1.25 : 0.85
        readonly property real grain: Theme.grain
        width: root.width; height: root.height
        mesh: GridMesh { resolution: Qt.size(63, 1) }
        vertexShader: Qt.resolvedUrl("../shaders/range.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../shaders/range.frag.qsb")
    }
    // Sombra tendida en la página, hacia atrás y a la derecha: la luz entra por delante a la izquierda.
    Paper {
        visible: root.reach > 0.01
        soft: 9
        tint: Theme.alpha(Theme.shadow, Theme.dark ? 0.75 : 0.34)
        transform: Matrix4x4 { matrix: root.owner.plane(Qt.vector3d(168 + 0.3 * root.height * root.reach, 0.5, root.away + root.height * root.reach), Qt.vector3d(1, 0, 0), Qt.vector3d(-0.3 * root.reach, 0, -root.reach)) }
    }
    readonly property real reach: 0.62 * Math.sin(angle) * grown
    Paper {
        id: sheet
        visible: root.grown > 0.01
        // Cuanto más lejos, más se funde con el cielo.
        tint: Theme.mix(Theme.mix(Theme.mix(Theme.second, Theme.paper, 0.35), root.sky, 0.62 - 0.12 * root.place), root.hot && !root.on ? Theme.mix(Theme.accent, Theme.bloom, 0.4) : Theme.accent, Math.max(root.lit, root.hot ? 0.35 : 0))
        crest: Theme.alpha(Theme.mix(Theme.raised, "#ffffff", Theme.dark ? 0.35 : 0.8), 0.75)
        transform: Matrix4x4 {
            matrix: {
                const up = Math.sin(root.angle) * root.grown, back = Math.cos(root.angle) * root.grown;
                return root.owner.plane(Qt.vector3d(168, root.height * up, root.away + root.height * back), Qt.vector3d(1, 0, 0), Qt.vector3d(0, -up, -back));
            }
        }
        // Solo cuenta el papel: por encima de la cresta se pulsa la sierra que asoma detrás.
        Tap {
            id: over
            onClicked: root.owner.choose(root.kind)
            containmentMask: QtObject {
                function contains(p: point): bool {
                    const at = p.x / root.width * 62 + 1, i = Math.floor(at);
                    if (i < 1 || i > 62 || p.y > root.height) return false;
                    const v = root.story[i] + (root.story[i + 1] - root.story[i]) * (at - i);
                    return v >= 0 && root.height - p.y <= 14 + root.tall * v;
                }
            }
        }
        // Al pasar el cursor por la elegida, cuánto marcaba en ese momento.
        Item {
            id: needle
            visible: root.on && root.hot && root.rise > 0.95 && value >= 0
            readonly property int back: Math.max(0, Math.min(62, Math.round(62 - over.mouseX / root.width * 62)))
            readonly property real value: root.story[63 - back]
            x: root.width * (62 - back) / 62
            readonly property real peak: root.height - 7 - root.tall * value
            Rectangle { x: -0.75; y: needle.peak; width: 1.5; height: root.height - y; color: Theme.accentInk; opacity: 0.6 }
            Rectangle { x: -5; y: needle.peak - 5; width: 10; height: 10; radius: 5; color: Theme.accent; border.width: 2; border.color: Theme.raised }
        }
    }
    readonly property bool probing: needle.visible
    readonly property int probeBack: needle.back
    readonly property real probeValue: needle.value
    onProbingChanged: tell()
    onProbeBackChanged: tell()
    onProbeValueChanged: tell()
    function tell(): void { if (on) owner.probe = probing ? { seconds: probeBack * Perf.every / 1000, value: probeValue } : null; }

    // Nombre y cifra, impresos a su izquierda.
    Item {
        width: 150; height: 52
        transform: Matrix4x4 { matrix: root.owner.plane(Qt.vector3d(-8, 0.5, root.away + 60), Qt.vector3d(1, 0, 0), Qt.vector3d(0, 0, -1.5)) }
        opacity: Math.max(0, Math.min(1, Math.min(root.rise, root.lift) * 2 - 0.6))
        Column {
            anchors { right: parent.right; rightMargin: 14; bottom: parent.bottom; bottomMargin: 8 }
            T { anchors.right: parent.right; role: "serif"; size: 23; font.italic: root.on; text: root.owner.names[root.kind]; color: root.on ? Theme.accent : root.hot ? Theme.ink : Theme.ink2; Behavior on color { Tint {} } }
        }
        Tap { onClicked: root.owner.choose(root.kind) }
    }
}
