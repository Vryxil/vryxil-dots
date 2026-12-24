// Rendimiento (SUPER + P). Una arcada de papel: cinco nichos de arcos anidados que se levantan uno a uno según lo que
// trabaja cada recurso. Entre lectura y lectura no se mueve nada: la pantalla solo se redibuja al cambiar una cifra.
import QtQuick
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "performance"
    openMs: 1200
    closeMs: 580
    onAliveChanged: Perf.watching = alive

    FocusScope {
        id: root
        focus: true
        readonly property var kinds: Perf.kinds
        readonly property var names: ({ cpu: "Procesador", memory: "Memoria", graphics: "Gráfica", disk: "Disco", network: "Red" })
        property int first: 0                   // el que estaba elegido al abrir: de él parte la ola
        Component.onCompleted: first = active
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
        // Al abrir, cada pieza tiene su momento; al cerrar, lo último en llegar es lo primero en irse, y la hoja se
        // pliega ya vacía.
        function phase(from: real, to: real): real {
            if (!Motion.full) return 1;
            const p = overlay.progress;
            if (!overlay.open) {
                const gone = from > 0 ? 0.46 + from * 0.4 : 0, out = Math.max(0, (p - gone) / (1 - gone));
                return out * out * (3 - 2 * out);
            }
            return 1 - Math.pow(1 - Math.max(0, Math.min(1, (p - from) / (to - from))), 4);
        }
        // La hoja recibe el tiempo tal cual: sus pliegues ya frenan solos. Al cerrar espera a quedarse vacía.
        function sheet(open: real, close: real): real { return !Motion.full ? 1 : Math.min(1, overlay.progress / (overlay.open ? open : close)); }
        // Antes del gesto se dibuja todo una vez, sin que se vea: letras y sombreadores quedan listos y no lo frenan.
        readonly property bool priming: overlay.progress < 0.003
        function shown(from: real, to: real): real { return priming ? 0.002 : phase(from, to); }
        function spring(from: real, to: real): real {
            if (!Motion.full || !overlay.open) return phase(from, to);
            const t = Math.max(0, Math.min(1, (overlay.progress - from) / (to - from))) - 1;
            return 1 + 2.7 * t * t * t + 1.7 * t * t;
        }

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
                progress: root.sheet(0.4, 0.62)
                folds: 5
                stagger: 1.1
                bleed: 60
                eaves: 0
                Sheet { anchors.fill: parent; anchors.topMargin: -40; elevation: 1; radii: Qt.vector4d(0, 0, 120, 28); color: Theme.dark ? Theme.paper : Theme.mix(Theme.paper, Theme.bloom, 0.32) }
                MouseArea { anchors.fill: parent }
            }

            // El arco une el nicho elegido con sus detalles, y se desliza de uno a otro.
            Item {
                id: base
                readonly property real pitch: (stage.width - 64) / root.kinds.length
                readonly property real arrival: root.shown(0.34, 0.72)
                // Todos los nichos miran al elegido.
                property real gaze: root.active
                Behavior on gaze { Move { ms: 560; curve: Motion.glide } }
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
                    readonly property real start: 0.18 + Math.abs(index - root.first) * 0.06
                    x: 32 + base.pitch * index; width: base.pitch; height: 428
                    Niche {
                        x: -14; y: 12; width: parent.width + 28; height: 312
                        load: root.levels[post.modelData] * root.spring(post.start + 0.14, post.start + 0.56)
                        gaze: post.index - base.gaze
                        arrival: root.phase(post.start, post.start + 0.42)
                        visible: root.priming || arrival > 0
                        chosen: post.on
                        hot: tap.hovered
                    }
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 330 + 14 * (1 - opacity)
                        spacing: -5
                        opacity: root.shown(post.start + 0.2, post.start + 0.5)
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
