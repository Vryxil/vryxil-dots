// Rendimiento (SUPER + P). Cinco farolillos de papel cuelgan del borde de la pantalla: cada uno se despliega y se
// enciende según lo que trabaja. Entre lectura y lectura no se mueve nada: la pantalla solo se redibuja al cambiar una cifra.
import QtQuick
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "performance"
    linear: true
    openMs: 1350
    closeMs: 420
    onAliveChanged: Perf.watching = alive

    FocusScope {
        id: root
        focus: true
        readonly property var kinds: Perf.kinds
        readonly property var names: ({ cpu: "Procesador", memory: "Memoria", graphics: "Gráfica", disk: "Disco", network: "Red" })
        readonly property int active: Math.max(0, kinds.indexOf(Perf.chosen))
        function choose(kind: string): void { Perf.chosen = kind; }
        function go(d: int): void { choose(kinds[(active + d + kinds.length) % kinds.length]); }
        Keys.onPressed: e => {
            e.accepted = true;
            if (e.key === Qt.Key_Left || e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) go(-1);
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down || e.key === Qt.Key_Tab || e.key === Qt.Key_Space) go(1);
            else if (e.key >= Qt.Key_1 && e.key < Qt.Key_1 + kinds.length) choose(kinds[e.key - Qt.Key_1]);
            else e.accepted = false;
        }

        // ------------------------------------------------ ritmo
        // Al abrir, cada pieza tiene su momento; al cerrar, lo último en llegar es lo primero en irse.
        function phase(from: real, to: real): real {
            if (!Motion.full) return 1;
            const p = overlay.progress;
            if (!overlay.open) {
                const out = Math.max(0, (p - from * 0.9) / (1 - from * 0.9));
                return out * out * (3 - 2 * out);
            }
            return 1 - Math.pow(1 - Math.max(0, Math.min(1, (p - from) / (to - from))), 4);
        }
        function spring(from: real, to: real): real {
            if (!Motion.full || !overlay.open) return phase(from, to);
            const t = Math.max(0, Math.min(1, (overlay.progress - from) / (to - from))) - 1;
            return 1 + 2.7 * t * t * t + 1.7 * t * t;
        }
        // Balanceo que se apaga solo: t va de 0 a 1.
        function pendulum(t: real, swing: real): real { return t <= 0 || t >= 1 ? 0 : swing * Math.sin(t * 13) * Math.pow(1 - t, 2); }

        // Los niveles avanzan en seis pasos por lectura y se paran. Animarlos a la frecuencia de la pantalla
        // obligaba a redibujarla entera sin descanso; así apenas cuesta y el ojo no lo nota.
        property var from: Perf.levels
        property var levels: Perf.levels
        property int beat: 0
        Connections {
            target: Perf
            function onRead(): void {
                root.from = root.levels;
                const far = root.kinds.some(k => Math.abs(Perf.levels[k] - root.from[k]) > 0.025);
                if (!far || !Motion.full) { root.levels = Perf.levels; return; }
                root.beat = 0;
                pace.start();
            }
        }
        Timer {
            id: pace
            interval: 45; repeat: true
            onTriggered: {
                const t = ++root.beat / 6, e = 1 - Math.pow(1 - t, 3), next = {};
                for (const k of root.kinds) next[k] = root.from[k] + (Perf.levels[k] - root.from[k]) * e;
                root.levels = next;
                if (t >= 1) stop();
            }
        }

        // Al elegir uno, su hilo da un tironcito.
        property real tug: 1
        NumberAnimation { id: pull; target: root; property: "tug"; from: 0; to: 1; duration: Motion.d(1100) }
        onActiveChanged: if (Motion.full) pull.restart()

        Item {
            id: stage
            readonly property real k: Math.min(1.45, (root.width - 40) / width, (root.height - 34) / height)
            width: 1090; height: 612
            anchors.horizontalCenter: parent.horizontalCenter
            scale: k
            transformOrigin: Item.Top
            opacity: Motion.full ? 1 : overlay.progress

            Pleat {
                anchors.fill: parent
                progress: root.phase(0, 0.44)
                folds: 5
                bleed: 60
                Sheet { anchors.fill: parent; anchors.topMargin: -40; elevation: 1; radii: Qt.vector4d(0, 0, 120, 28); color: Theme.dark ? Theme.paper : Theme.mix(Theme.paper, Theme.bloom, 0.32) }
                MouseArea { anchors.fill: parent }
            }

            // El arco une el farol elegido con sus detalles, y se desliza de uno a otro.
            Item {
                id: base
                readonly property real pitch: (stage.width - 64) / root.kinds.length
                readonly property real arrival: root.phase(0.34, 0.74)
                x: 32; y: 428 + 26 * (1 - arrival)
                width: stage.width - 64; height: 160
                opacity: arrival
                Sheet {
                    x: root.active * base.pitch + (base.pitch - width) / 2
                    y: -118; width: 178; height: 136
                    Behavior on x { Move { ms: 560; curve: Motion.glide } }
                    radii: Qt.vector4d(89, 89, 0, 0); color: Theme.raised; borderOpacity: 0
                }
                Sheet { anchors.fill: parent; color: Theme.raised; borderOpacity: 0; radii: Qt.vector4d(14, 14, 58, 14) }
                PerfCards { anchors.fill: parent }
            }

            Repeater {
                model: root.kinds
                Item {
                    id: post
                    required property string modelData
                    required property int index
                    readonly property bool on: root.active === index
                    readonly property var head: Perf.headline(modelData)
                    readonly property real start: 0.16 + index * 0.055
                    x: 32 + base.pitch * index; width: base.pitch; height: 428
                    Lantern {
                        width: parent.width
                        kind: post.index
                        radius: [70, 74, 68, 78, 68][post.index]
                        cord: [48, 68, 40, 78, 54][post.index]
                        level: root.levels[post.modelData]
                        arrival: root.phase(post.start, post.start + 0.3)
                        spread: root.spring(post.start + 0.2, post.start + 0.52)
                        chosen: post.on
                        hot: tap.hovered
                        sway: root.pendulum(Motion.full && overlay.open ? (overlay.progress - post.start - 0.05) / (0.95 - post.start) : 0, post.index % 2 ? -5 : 5) + (post.on ? root.pendulum(root.tug, 2.6) : 0)
                    }
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 330
                        spacing: -5
                        opacity: root.phase(post.start + 0.3, post.start + 0.55)
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 4
                            T { id: figure; role: "display"; size: 50; text: post.head.value; color: Theme.ink; font.features: ({ "tnum": 1 }) }
                            T { anchors.baseline: figure.baseline; role: "caption"; size: 13; text: post.head.unit; color: Theme.ink2 }
                        }
                        T { anchors.horizontalCenter: parent.horizontalCenter; role: "serif"; size: 18; font.italic: true; text: root.names[post.modelData]; color: post.on ? Theme.accent : tap.hovered ? Theme.ink : Theme.ink2; Behavior on color { Tint {} } }
                    }
                    Tap { id: tap; onClicked: root.choose(post.modelData) }
                }
            }
        }
    }
}
