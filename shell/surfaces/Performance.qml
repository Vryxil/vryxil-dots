// Rendimiento (SUPER + P). Un libro desplegable: la cubierta se levanta, la página se tiende y el uso del equipo
// se alza en sierras de papel plisado, una por recurso, con los dos últimos minutos recortados en la cresta.
import QtQuick
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "performance"
    linear: true
    openMs: 1750
    closeMs: 460
    onAliveChanged: Perf.watching = alive
    readonly property int lived: Perf.tick          // despierta el contador al iniciar sesión: al abrir ya hay historia

    FocusScope {
        id: root
        focus: true
        readonly property var kinds: Perf.kinds
        readonly property var names: ({ cpu: "Procesador", memory: "Memoria", graphics: "Gráfica", disk: "Disco", network: "Red" })
        readonly property var icons: ({ cpu: "chip", memory: "layers", graphics: "display", disk: "disk", network: "exchange" })
        readonly property int active: Math.max(0, kinds.indexOf(Perf.chosen))
        property var probe: null            // { seconds, value } bajo el cursor
        function choose(kind: string): void { Perf.chosen = kind; }
        function go(d: int): void { choose(kinds[(active + d + kinds.length) % kinds.length]); }
        Keys.onPressed: e => {
            e.accepted = true;
            if (e.key === Qt.Key_Left || e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) go(-1);
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down || e.key === Qt.Key_Tab || e.key === Qt.Key_Space) go(1);
            else if (e.key >= Qt.Key_1 && e.key < Qt.Key_1 + kinds.length) choose(kinds[e.key - Qt.Key_1]);
            else e.accepted = false;
        }

        // Reparto del gesto. Al abrir, cada pieza tiene su momento; al cerrar, lo último en llegar es lo primero en irse.
        function phase(from: real, to: real): real {
            if (!Motion.full) return overlay.open || overlay.progress > 0.5 ? 1 : 0;
            const p = overlay.progress;
            if (!overlay.open) {
                const out = Math.max(0, (p - from * 0.95) / (1 - from * 0.95));
                return out * out * (3 - 2 * out);
            }
            const t = Math.max(0, Math.min(1, (p - from) / (to - from)));
            return 1 - Math.pow(1 - t, 4);
        }
        // Igual, pero pasándose un poco antes de asentarse, como el papel que se tensa.
        function spring(from: real, to: real): real {
            if (!Motion.full || !overlay.open) return phase(from, to);
            const t = Math.max(0, Math.min(1, (overlay.progress - from) / (to - from))) - 1;
            return 1 + 2.4 * t * t * t + 1.4 * t * t;
        }

        // El libro cerrado sube desde abajo, sin transparencias; al irse, se pliega y cae.
        readonly property real drop: !Motion.full ? 0 : overlay.open ? 1 - phase(0, 0.36) : Math.pow(Math.max(0, 1 - overlay.progress * 1.7), 2)

        // Cada lectura nueva empuja la sierra un paso y se queda quieta hasta la siguiente.
        property real slide: 1
        property int parity: 0
        Connections {
            target: Perf
            function onTickChanged(): void { root.parity = Perf.tick % 2; if (Motion.none) root.slide = 1; else push.restart(); }
        }
        NumberAnimation { id: push; target: root; property: "slide"; from: 0; to: 1; duration: Motion.full ? 900 : 1; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.glide }

        // ------------------------------------------------ cámara
        // El borde delantero de la página es el eje: no se mueve al inclinar la cámara ni al mirar de lado,
        // y de él cuelga la solapa con los datos.
        readonly property real wide: 1080
        readonly property real deep: 400
        readonly property real tall: 330     // alto de la página del fondo
        readonly property real k: Math.min(1.5, (width - 56) / wide, (height - 76) / 700)
        property real look: 0               // -1 … 1, de dónde mira el cursor
        property real nod: 0
        Behavior on look { Move { ms: 700; curve: Motion.unfold } }
        Behavior on nod { Move { ms: 700; curve: Motion.unfold } }
        HoverHandler {
            enabled: Motion.full && overlay.open
            onPointChanged: { root.look = Math.max(-1, Math.min(1, (point.position.x / root.width - 0.5) * 2)); root.nod = Math.max(-1, Math.min(1, (point.position.y / root.height - 0.5) * 2)); }
        }
        readonly property real pitch: (84 - 46 * root.phase(0.06, 0.58) - 2.2 * nod) * Math.PI / 180
        readonly property real drift: -0.17 * look * root.phase(0.3, 0.9)
        readonly property real focal: 1500
        readonly property vector2d eye: Qt.vector2d(wide / 2, 470)     // punto de fuga, y altura del borde delantero

        // Coloca un plano en la escena. o: su esquina superior izquierda; u y v: hacia dónde van su ancho y su alto.
        // Cada vector es (x, altura, fondo). Todas las piezas pasan por aquí, así que comparten cámara.
        function plane(o: vector3d, u: vector3d, v: vector3d): matrix4x4 {
            const c = Math.cos(pitch), s = Math.sin(pitch), f = focal;
            const w = p => (p.z * c - p.y * s) / f, x = p => p.x + drift * p.z, y = p => -(p.y * c + p.z * s);
            const uw = w(u), vw = w(v), ow = 1 + w(Qt.vector3d(o.x - eye.x, o.y, o.z));
            return Qt.matrix4x4(
                x(u) + eye.x * uw, x(v) + eye.x * vw, 0, o.x - eye.x + drift * o.z + eye.x * ow,
                y(u) + eye.y * uw, y(v) + eye.y * vw, 0, y(o) + eye.y * ow,
                0, 0, 1, 0,
                uw, vw, 0, ow);
        }

        Item {
            id: stage
            width: root.wide
            height: 690
            anchors.horizontalCenter: parent.horizontalCenter
            y: (root.height - height * root.k) * 0.5 + 14 + root.drop * root.height
            scale: root.k * (1 - 0.12 * root.drop)
            transformOrigin: Item.Top
            opacity: Motion.full ? 1 : overlay.progress

            // ------------------------------------------------ solapa con los datos
            Pleat {
                id: flap
                y: root.eye.y - 1
                width: root.wide
                height: 206
                progress: root.phase(0.34, 0.86)
                folds: 3
                bleed: 56
                Sheet { anchors.fill: parent; elevation: 1; radii: Qt.vector4d(0, 0, 64, 16) }
                PerfCards { anchors.fill: parent; owner: root }
            }

            // ------------------------------------------------ página
            Item {
                id: page
                width: root.wide; height: root.deep
                z: -20
                transform: Matrix4x4 { matrix: root.plane(Qt.vector3d(0, 0, root.deep), Qt.vector3d(1, 0, 0), Qt.vector3d(0, 0, -1)) }
                Sheet { anchors.fill: parent; radius: 3; color: Theme.mix(Theme.paper, Theme.raised, Theme.dark ? 0.5 : 0); borderOpacity: 0.4 }
                MouseArea { anchors.fill: parent }
                // Minutos impresos en el papel: las líneas huyen hacia el fondo y dan la medida de la profundidad.
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        x: 168 + 880 * index / 4; width: 1.5
                        y: 20; height: parent.height - 68
                        color: Theme.line; opacity: index % 2 ? 0.45 : 0.9
                        antialiasing: true
                    }
                }
                // Las palabras van estiradas, como las pintadas en una carretera: tumbadas se leen a su tamaño.
                Repeater {
                    model: ["hace 2 min", "hace 1 min", "ahora"]
                    T {
                        required property string modelData
                        required property int index
                        x: 168 + 440 * index - (index === 0 ? 0 : index === 1 ? width / 2 : width)
                        y: root.deep - 14 - height
                        role: "caption"; size: 14; text: modelData; color: Theme.ink3
                        transform: Scale { origin.y: height; yScale: 1.5 }
                    }
                }
                Kbd { x: 22; y: root.deep - 22 - height; keys: "← →"; transform: Scale { origin.y: 20; yScale: 1.4 } }
                // Sombra en el pliegue con el fondo.
                Rectangle {
                    width: parent.width; height: 70
                    gradient: Gradient {
                        GradientStop { position: 0; color: Theme.alpha(Theme.shadow, Theme.dark ? 0.55 : 0.22) }
                        GradientStop { position: 1; color: Theme.alpha(Theme.shadow, 0) }
                    }
                }
            }

            // ------------------------------------------------ fondo: cielo por dentro, cubierta por fuera
            Item {
                id: back
                readonly property real angle: root.spring(0.14, 0.7) * 96 * Math.PI / 180
                readonly property bool inside: angle > root.pitch
                width: root.wide; height: root.tall
                z: inside ? -30 : 30
                transform: Matrix4x4 {
                    matrix: {
                        const up = Math.sin(back.angle), away = -Math.cos(back.angle);
                        return root.plane(Qt.vector3d(0, root.tall * up, root.deep + root.tall * away), Qt.vector3d(1, 0, 0), Qt.vector3d(0, -up, -away));
                    }
                }
                readonly property vector4d arch: Qt.vector4d(root.tall * 0.9, root.tall * 0.9, 3, 3)
                Sheet { visible: back.inside; anchors.fill: parent; radii: back.arch; elevation: 0.7; color: Theme.mix(Theme.paper, Theme.bloom, Theme.dark ? 0.3 : 0.42) }
                PerfSky { visible: back.inside; anchors.fill: parent; owner: root; arrival: root.phase(0.5, 1) }
                // La cubierta solo se ve mientras se abre.
                Item {
                    visible: !back.inside
                    anchors.fill: parent
                    transform: Scale { yScale: -1; origin.y: root.tall / 2 }
                    Sheet { anchors.fill: parent; radii: Qt.vector4d(3, 3, root.tall * 0.9, root.tall * 0.9); elevation: 0.7; color: Theme.bloom }
                    Mark { anchors.horizontalCenter: parent.horizontalCenter; y: 76; width: 74; height: 74; color: Theme.bloomInk }
                    T { anchors.horizontalCenter: parent.horizontalCenter; y: 164; role: "display"; size: 62; text: "Rendimiento"; color: Theme.bloomInk }
                }
            }

            // ------------------------------------------------ sierras
            Repeater {
                model: root.kinds
                PerfRange {
                    required property string modelData
                    required property int index
                    owner: root
                    kind: modelData
                    // La elegida, delante; las demás conservan su orden detrás.
                    row: index === root.active ? 4 : index < root.active ? index : index - 1
                    rise: root.spring(0.5 + row * 0.055, 0.8 + row * 0.055)
                }
            }
        }
    }
}
