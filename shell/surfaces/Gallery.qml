// Galería de fondos (SUPER + W).
//
// Un leporello: el libro plegado en zigzag de las editoriales de arte. La hoja
// elegida queda abierta y de frente; las demás esperan plegadas a los lados.
// Toda la geometría sale de `pos`, la posición animada dentro de la colección.
import QtQuick
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "gallery"
    veil: false
    openMs: 1150
    closeMs: 640

    FocusScope {
        id: root
        focus: true
        anchors.fill: parent

        // ---------------------------------------------------------- selección
        readonly property var groups: Wallpapers.collections
        property string group: "all"
        readonly property int groupIndex: Math.max(0, groups.findIndex(g => g.id === group))
        property var items: groups[groupIndex]?.items ?? []
        property int index: 0
        readonly property var item: items[index] ?? null
        readonly property bool inUse: item !== null && item.path === Wallpapers.current.path
        readonly property bool favorite: item !== null && Wallpapers.favorites.includes(item.path)
        property real pos: 0
        property bool jumping: false
        Behavior on pos { enabled: !root.jumping && !drag.active; Move { ms: 760 } }

        function jump(i: int): void {
            jumping = true;
            index = Math.max(0, Math.min(items.length - 1, i));
            pos = index;
            jumping = false;
        }
        function go(i: int): void {
            if (leaving || wish)
                return;
            if (i < 0 || i >= items.length) {
                bounce.to = i < 0 ? 1 : -1;
                bounce.restart();
                return;
            }
            index = i;
            pos = i;
        }
        function goGroup(d: int): void {
            const n = groupIndex + d;
            if (n < 0 || n >= groups.length || turning.running || leaving || wish)
                return;
            turning.next = groups[n].id;
            turning.start();
        }
        function apply(stay: bool): void {
            if (!item || leaving)
                return;
            // Con el libro aún a medio abrir no hay hoja que desplegar: en cuanto la haya.
            if (!stay && p < ripe) {
                wish = true;
                return;
            }
            const was = items.findIndex(i => i.path === Wallpapers.current.path);
            const from = was < 0 || was === index ? 0 : index > was ? 1 : -1;
            // Con la cortina plisada es la propia hoja la que se despliega; con el velo, la galería se cierra y después cambia el fondo.
            const unfolds = !stay && Wallpapers.style === "pleat";
            if (unfolds) {
                sharp.take();
                cloth.lift();
                leaving = true;
            }
            Wallpapers.apply(item, from, stay || Wallpapers.style === "none" ? "" : Ui.screen.name, unfolds);
            if (stay)
                pulse.restart();
            else if (unfolds)
                growing.start();
            else
                Ui.hide();
        }
        // Si la biblioteca cambia con la galería abierta, la selección se conserva.
        property string keep: ""
        onItemChanged: if (item) keep = item.path
        onItemsChanged: {
            const i = items.findIndex(x => x.path === keep);
            jump(i >= 0 ? i : Math.min(index, Math.max(0, items.length - 1)));
        }
        Component.onCompleted: {
            jump(Math.max(0, items.findIndex(i => i.path === Wallpapers.current.path)));
            widen();
            Wallpapers.rescan();
        }

        Keys.onPressed: e => {
            e.accepted = true;
            switch (e.key) {
            case Qt.Key_Left: go(index - 1); break;
            case Qt.Key_Right: go(index + 1); break;
            case Qt.Key_Up: goGroup(-1); break;
            case Qt.Key_Down: goGroup(1); break;
            case Qt.Key_Home: go(0); break;
            case Qt.Key_End: go(items.length - 1); break;
            case Qt.Key_PageUp: go(Math.max(0, index - 5)); break;
            case Qt.Key_PageDown: go(Math.min(items.length - 1, index + 5)); break;
            case Qt.Key_Return: case Qt.Key_Enter: apply(false); break;
            case Qt.Key_Space: apply(true); break;
            case Qt.Key_F: if (item) Wallpapers.toggleFavorite(item.path); break;
            case Qt.Key_R: Wallpapers.rescan(); break;
            case Qt.Key_Comma: Ui.settings("wallpapers"); break;
            default: e.accepted = false;
            }
        }

        // ---------------------------------------------------------- coreografía
        readonly property real p: overlay.progress
        function phase(from: real, to: real): real {
            const t = Math.max(0, Math.min(1, (p - from) / (to - from)));
            return overlay.open ? 1 - Math.pow(1 - t, 3.2) : t * t * (3 - 2 * t);
        }
        // Al elegir, la hoja se despliega hasta ser el fondo: el libro se cierra tras ella, el escenario se levanta como un
        // estor y deja ver el fondo que había, y la hoja lo va cubriendo.
        property bool leaving: false
        property bool wish: false           // han elegido antes de que el libro acabara de abrirse
        readonly property real ripe: 0.62
        onPChanged: if (wish && p >= ripe) { wish = false; apply(false); }
        // Con la galería ya quieta se dibuja una vez, sin que se vea, lo que hará falta al elegir: el sombreador y el fondo
        // que había quedan listos y el gesto responde al momento.
        property bool warming: false
        Timer { id: warm; interval: 60; onTriggered: root.warming = false }
        function rehearse(): void { if (!leaving) { warming = true; warm.restart(); } }
        Component.onDestruction: { Wallpapers.commit(); if (!covered) Wallpapers.settled = ""; }
        property real grow: 0
        onGrowChanged: if (grow > 0.5) Wallpapers.commit()
        function part(from: real, to: real): real { const t = Math.max(0, Math.min(1, (grow - from) / (to - from))); return t * t * (3 - 2 * t); }
        readonly property bool covered: grow === 1
        property real fan: 1                // se cierra y se abre al cambiar de colección
        readonly property real spread: leaving ? 1 - part(0, 0.34) : (overlay.open ? phase(0.28, 1) : phase(0.4, 1)) * fan
        opacity: leaving && !overlay.open ? p : 1

        SequentialAnimation {
            id: growing
            NumberAnimation { target: root; property: "grow"; to: 1; duration: Motion.d(1500) }
            ScriptAction { script: { handoff.start(); Wallpapers.covered = true; } }
        }
        // Si se cierra a medio gesto, lo termina el fondo por su cuenta.
        Connections {
            target: overlay
            function onOpenChanged(): void {
                if (overlay.open)
                    return;
                root.wish = false;
                if (root.leaving && !root.covered) {
                    growing.stop();
                    Wallpapers.commit();
                    Wallpapers.settled = "";
                }
            }
        }
        // No se retira hasta que el fondo de verdad esté dibujado debajo.
        Timer { id: handoff; interval: 1500; onTriggered: Ui.hide() }
        Connections {
            target: Wallpapers
            function onSettledChanged(): void { if (handoff.running) { handoff.stop(); Ui.hide(); } }
        }
        SequentialAnimation {
            id: turning
            property string next
            Move { target: root; property: "fan"; to: 0; ms: 280; curve: Motion.fold }
            ScriptAction { script: { root.ring = 0; root.group = turning.next; root.jump(Math.max(0, root.items.findIndex(i => i.path === Wallpapers.current.path))); } }
            Move { target: root; property: "fan"; to: 1; ms: 820 }
        }
        property real tug: 0                // tirón elástico al llegar a un extremo
        SequentialAnimation {
            id: bounce
            property int to: 1
            Move { target: root; property: "tug"; to: bounce.to * 0.11; ms: 140 }
            Move { target: root; property: "tug"; to: 0; ms: 520; curve: Motion.swing }
        }
        property real press: 0              // la hoja se asienta al probar un fondo
        SequentialAnimation {
            id: pulse
            Move { target: root; property: "press"; to: 1; ms: 160 }
            Move { target: root; property: "press"; to: 0; ms: 620; curve: Motion.swing }
        }

        // ---------------------------------------------------------- geometría
        readonly property real heroH: Math.min(height * 0.55, width * 0.58 * 9 / 16)
        readonly property real heroW: heroH * 16 / 9
        readonly property real heroTop: height * 0.135
        readonly property real pitch: Math.max(64, (width - heroW) * 0.142)
        readonly property real depth: pitch * 1.75
        readonly property int reachable: 9  // hojas a cada lado
        // Bisagras (x, z) para una hoja central exacta; índice 0 = bisagra −reachable.
        readonly property var edges: {
            const open = j => { const t = Math.max(0, Math.min(1, spread * 1.7 - 0.7 * j / reachable)); return t * t * (3 - 2 * t); };
            const right = [Qt.point(heroW / 2 * Math.max(0.02, open(0)), 0)];
            for (let j = 1; j <= reachable; j++) {
                const o = open(j);
                right.push(Qt.point(right[j - 1].x + pitch * Math.pow(0.95, j) * (0.03 + 0.97 * o), (j % 2 ? depth * (1.25 - 0.25 * o) : 0) + j * 14));
            }
            return [...right.map(e => Qt.point(-e.x, e.y)).reverse(), ...right];
        }
        function hinge(r: real): point {
            const at = Math.max(0, Math.min(edges.length - 1.001, r + reachable));
            const i = Math.floor(at), f = at - i;
            return Qt.point(width / 2 + edges[i].x + (edges[i + 1].x - edges[i].x) * f, edges[i].y + (edges[i + 1].y - edges[i].y) * f);
        }
        readonly property real here: pos + tug * -1

        // La cámara sigue al cursor unos pocos píxeles.
        property real lookX: 0
        property real lookY: 0
        Behavior on lookX { Move { ms: 700 } }
        Behavior on lookY { Move { ms: 700 } }

        // ---------------------------------------------------------- escenario
        // El fondo que había. Espera cargado: al elegir tiene que estar ya ahí cuando el escenario se levante.
        Wall {
            id: before
            property string path
            readonly property bool shows: root.leaving && !root.covered && status === Image.Ready
            source: path
            visible: shows || root.warming
            drift: Wallpapers.drift(Ui.screen)
            density: Screen.devicePixelRatio || 1
            onStatusChanged: if (status === Image.Ready) root.rehearse()
            function take(): void { if (!root.leaving && root.p > 0.99) path = Wallpapers.current.render ?? ""; }
            Connections { target: Wallpapers; function onCurrentChanged(): void { before.take(); } }
            Connections { target: overlay; function onProgressChanged(): void { if (before.path === "") before.take(); } }
        }
        property color wall: item?.stage[Theme.mode] ?? Theme.stage
        Behavior on wall { ColorAnimation { duration: Motion.d(800); easing.type: Easing.OutCubic } }

        Pleat {
            anchors.fill: parent
            visible: !root.covered
            still: root.leaving
            progress: !root.leaving ? Math.min(1, root.p / (overlay.open ? 0.5 : 0.62)) : before.shows ? 1 - root.part(0.05, 0.5) : 1
            folds: 7
            stagger: 1.1
            strength: 0.7
            ShaderEffect {
                anchors.fill: parent
                readonly property vector2d size: Qt.vector2d(width, height)
                readonly property vector2d lamp: Qt.vector2d(0.36 + root.lookX * 0.03, 0.2 + root.lookY * 0.02)
                readonly property real floorY: root.heroTop + root.heroH + 8
                readonly property real reach: root.heroW * 0.5 * root.spread + root.pitch * 3 * root.spread
                readonly property real grain: Theme.grain
                readonly property color tint: root.wall
                fragmentShader: Qt.resolvedUrl("../shaders/stage.frag.qsb")
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: e => {
                if (Motion.full) {
                    root.lookX = (e.x / width - 0.5) * 2;
                    root.lookY = (e.y / height - 0.5) * 2;
                }
            }
            readonly property Steps wheel: Steps { travel: 36; level: false }
            onWheel: e => { const n = wheel.take(e); if (n) root.go(root.index - n); }
            onClicked: e => {
                const hit = root.leafAt(e.x, e.y);
                if (hit === root.index)
                    root.apply(false);
                else if (hit >= 0)
                    root.go(hit);
            }
        }
        function leafAt(x: real, y: real): int {
            if (y < heroTop - 10 || y > heroTop + heroH + 10)
                return -1;
            for (let o = 0; o <= reachable; o++)
                for (const i of o ? [index - o, index + o] : [index])
                    if (i >= 0 && i < items.length && x >= project(hinge(i - pos)) && x <= project(hinge(i - pos + 1)))
                        return i;
            return -1;
        }
        readonly property real camera: 1500
        readonly property point eye: Qt.point(width / 2 + lookX * 46, heroTop + heroH * 0.46 + lookY * 26)
        function project(h: point): real { return eye.x + (h.x - eye.x) * camera / (camera + h.y); }
        function corners(hero: real): vector4d { const r = 6 + 8 * hero; return Qt.vector4d(r, r, 6 + heroH * 0.12 * hero, r); }

        DragHandler {
            id: drag
            target: null
            yAxis.enabled: false
            property real start: 0
            onActiveChanged: {
                if (active) start = root.pos;
                else root.go(Math.max(0, Math.min(root.items.length - 1, Math.round(root.pos - centroid.velocity.x * 0.0006))));
            }
            onActiveTranslationChanged: if (active) root.pos = Math.max(-0.3, Math.min(root.items.length - 0.7, start - activeTranslation.x / (root.heroW * 0.6)))
        }

        // ---------------------------------------------------------- hojas
        // Diecinueve hojas que se reciclan: el coste no depende del tamaño de la biblioteca.
        // Las imágenes entran del centro hacia fuera: si llegaran todas a la vez, la gráfica las
        // recibiría en un solo fotograma y el libro daría un tirón a medio abrir.
        property int ring: 0
        function widen(): void {
            while (ring < reachable) {
                for (let i = 0; i < leaves.count; i++)
                    if (leaves.itemAt(i)?.loading)
                        return;
                ring++;
            }
        }
        Item {
            anchors.fill: parent
            // Hasta que les toca abrirse ya se dibujan, sin que se vean: así cada imagen llega a la gráfica según carga y no
            // todas en el fotograma en que asoman.
            readonly property bool closed: root.spread < 0.001
            visible: root.p > 0.001 && (!closed || overlay.open && !root.leaving)
            opacity: closed ? 0.004 : 1
            Repeater {
                id: leaves
                model: root.reachable * 2 + 1
                ShaderEffect {
                    id: leaf
                    required property int modelData
                    readonly property int slots: root.reachable * 2 + 1
                    readonly property int base: Math.round(root.pos) - root.reachable
                    readonly property int at: base + (((modelData - base) % slots) + slots) % slots
                    readonly property var entry: root.items[at] ?? null
                    readonly property real off: at - root.here
                    readonly property real hero: Math.max(0, 1 - Math.abs(off))     // cuánto tiene de hoja central
                    readonly property point h0: root.hinge(off)
                    readonly property point h1: root.hinge(off + 1)
                    readonly property real len: Math.max(1, Math.hypot(h1.x - h0.x, h1.y - h0.y))
                    readonly property real gap: Math.min(0.2, 4 / len)
                    readonly property real lean: (h1.y - h0.y) / len

                    width: 100; height: 100
                    visible: entry !== null && Math.abs(off) < root.reachable && !(root.leaving && at === root.index)
                    z: 50 - Math.abs(off)

                    readonly property real camera: root.camera
                    readonly property real aspect: entry ? entry.width / entry.height : 1.6
                    readonly property vector2d eye: Qt.vector2d(root.eye.x, root.eye.y)
                    readonly property vector2d view: Qt.vector2d(root.width, root.height)
                    readonly property real sink: 26 * root.press * hero - 34 * hero * (1 - root.press) * root.spread
                    readonly property vector2d from: Qt.vector2d(h0.x + (h1.x - h0.x) * gap, h0.y + (h1.y - h0.y) * gap + sink)
                    readonly property vector2d to: Qt.vector2d(h1.x - (h1.x - h0.x) * gap, h1.y - (h1.y - h0.y) * gap + sink)
                    readonly property vector2d face: Qt.vector2d(len, root.heroH)
                    readonly property real roof: root.heroTop
                    readonly property real shade: 1 - (0.52 * Math.max(0, lean) - 0.05 * Math.max(0, -lean) + 0.16 * Math.max(0, -lean))
                    readonly property real gloss: 0.55 * (1 - hero)
                    readonly property real dim: Math.min(0.86, Math.max(0, Math.abs(off) - 0.6) * 0.105)
                    readonly property vector4d radii: root.corners(hero)
                    readonly property color fog: root.wall
                    readonly property vector2d pan: Qt.vector2d(-root.lookX * hero * 0.9, -root.lookY * hero * 0.9)
                    property real ready: image.status === Image.Ready ? 1 : 0
                    Behavior on ready { enabled: leaf.entry !== null; NumberAnimation { duration: Motion.d(320) } }
                    property var source: at === root.index && sharp.ready ? sharp : image
                    readonly property bool loading: image.status === Image.Loading
                    readonly property alias picture: image

                    vertexShader: Qt.resolvedUrl("../shaders/panel.vert.qsb")
                    fragmentShader: Qt.resolvedUrl("../shaders/panel.frag.qsb")

                    Image {
                        id: image
                        visible: false
                        asynchronous: true
                        cache: false
                        mipmap: true
                        source: Math.abs(leaf.at - root.index) <= root.ring || root.ring >= root.reachable ? leaf.entry?.preview ?? "" : ""
                        onStatusChanged: if (status !== Image.Loading && root.ring < root.reachable) Qt.callLater(root.widen)
                    }
                }
            }
        }
        // Al detenerse, la hoja central se sustituye por la imagen a resolución de pantalla.
        Image {
            id: sharp
            property string path
            readonly property bool ready: status === Image.Ready && path === root.item?.render
            visible: false
            asynchronous: true
            cache: false
            mipmap: true
            autoTransform: true         // fotos de móvil con orientación EXIF
            source: path
            // Como la carga el fondo: al desplegarse tiene que llegar igual de nítida, también en una pantalla vertical.
            property real wide: 1
            sourceSize.width: wide
            function take(): void {
                if (path === root.item.render)
                    return;
                path = "";
                wide = Math.ceil(Math.max(root.width, root.height * root.item.width / root.item.height) * Wallpapers.over * (Screen.devicePixelRatio || 1));
                path = root.item.render;
            }
        }
        Timer {
            running: root.item !== null && sharp.path !== root.item?.render && root.p > 0.99
            interval: 420
            onTriggered: sharp.take()
        }

        // La hoja elegida, ya suelta del libro.
        Cloth {
            id: cloth
            anchors.fill: parent
            z: 90
            visible: root.leaving || root.warming
            opacity: root.leaving ? 1 : 0.004
            t: root.grow
            source: sharp.ready || !held ? sharp : held
            property var held: null
            drift: before.drift
            // Sale de donde esté la hoja en ese momento, aunque el libro aún se esté moviendo.
            function lift(): void {
                const off = root.index - root.here, hero = Math.max(0, 1 - Math.abs(off)), a = root.hinge(off), b = root.hinge(off + 1);
                const len = Math.max(1, Math.hypot(b.x - a.x, b.y - a.y)), gap = Math.min(0.2, 4 / len), sink = 26 * root.press * hero - 34 * hero * (1 - root.press) * root.spread;
                const at = k => Qt.point(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k + sink), left = at(gap), right = at(1 - gap);
                const x = root.project(left), k = root.camera / (root.camera + (left.y + right.y) / 2), face = len / root.heroH;
                from = Qt.rect(x, root.eye.y + (root.heroTop - root.eye.y) * k, root.project(right) - x, root.heroH * k);
                corners = root.corners(hero).times(k);
                aspect = root.item.width / root.item.height;
                const w = (face > aspect ? 1 : face / aspect) * 0.965, h = (face > aspect ? aspect / face : 1) * 0.965;
                cropFrom = Qt.vector4d(w, h, -root.lookX * hero * 0.45 * (1 - w), -root.lookY * hero * 0.45 * (1 - h));
                for (let i = 0; i < leaves.count; i++) if (leaves.itemAt(i)?.at === root.index) held = leaves.itemAt(i).picture;
            }
        }

        // Marcapáginas de satén: señala el fondo en uso.
        Item {
            readonly property real shown: root.inUse && !root.leaving ? 1 : 0
            property real fall: shown
            Behavior on fall { Move { ms: 620; curve: Motion.swing } }
            x: root.width / 2 + root.heroW / 2 - 74
            y: root.heroTop - 18
            z: 60
            width: 30
            height: 92 * fall * root.spread
            clip: true
            visible: height > 1
            Rectangle {
                width: parent.width
                height: 92
                y: parent.height - 92
                bottomLeftRadius: 15
                bottomRightRadius: 4
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.accent }
                    GradientStop { position: 0.55; color: Theme.mix(Theme.accent, Theme.paper, 0.22) }
                    GradientStop { position: 1; color: Theme.accent }
                }
                Mark { size: 15; anchors.horizontalCenter: parent.horizontalCenter; y: 64; color: Theme.accentInk; back: Theme.accent }
            }
        }

        // ---------------------------------------------------------- cabecera
        readonly property real chrome: (1 - part(0, 0.16)) * phase(0.55, 1)
        readonly property color ink: Theme.ink
        Item {
            id: head
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 40 }
            anchors.topMargin: 32
            height: 44
            opacity: root.chrome
            visible: opacity > 0.01
            transform: Translate { y: -26 * (1 - root.chrome) }
            Row {
                spacing: 12
                anchors.verticalCenter: parent.verticalCenter
                Mark { size: 22; anchors.verticalCenter: parent.verticalCenter }
                T { role: "serif"; size: 21; font.italic: true; text: "Fondos" }
            }
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: 6
                T {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, head.width - 330)
                    elide: Text.ElideRight
                    rightPadding: 12
                    role: "caption"
                    color: Wallpapers.error ? Theme.bad : Theme.ink3
                    text: Wallpapers.error || (Wallpapers.scanning ? "Buscando imágenes nuevas…"
                        : Wallpapers.rejected.length === 1 ? `${Wallpapers.rejected[0].path}: ${Wallpapers.rejected[0].reason.toLowerCase()}`
                        : Wallpapers.rejected.length ? `${Wallpapers.rejected.length} elementos no se han podido leer` : "")
                }
                Button { kind: "quiet"; icon: "refresh"; focusable: false; onClicked: Wallpapers.rescan() }
                Button { kind: "quiet"; icon: "folder"; focusable: false; onClicked: Ui.settings("wallpapers") }
                Button { kind: "quiet"; icon: "close"; focusable: false; onClicked: Ui.hide() }
            }
        }

        // ---------------------------------------------------------- peine: un diente por fondo
        Item {
            id: comb
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.heroTop + root.heroH + 34
            width: Math.min(root.heroW, root.items.length * 14)
            height: 22
            opacity: root.chrome
            visible: root.items.length > 1 && opacity > 0.01
            readonly property int teeth: Math.min(root.items.length, Math.floor(root.heroW / 7))
            readonly property real cell: width / Math.max(1, teeth)
            readonly property real cursor: root.items.length > 1 ? root.pos / (root.items.length - 1) * (teeth - 1) : 0
            Repeater {
                model: comb.teeth
                Rectangle {
                    required property int index
                    readonly property real near: Math.max(0, 1 - Math.abs(index - comb.cursor) / 1.6)
                    x: index * comb.cell + (comb.cell - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 2 + near * 1.5
                    height: 6 + near * 16
                    radius: 2
                    color: near > 0.4 ? Theme.accent : Theme.alpha(Theme.ink, 0.28)
                }
            }
            Tap {
                anchors.margins: -8
                onClicked: e => root.go(Math.round(Math.max(0, Math.min(1, (e.x - 8) / comb.width)) * (root.items.length - 1)))
            }
        }

        // ---------------------------------------------------------- pie
        Item {
            id: foot
            x: root.width / 2 - root.heroW / 2
            y: comb.y + 40
            width: root.heroW
            height: root.height - y - 28
            opacity: root.chrome
            visible: opacity > 0.01 && root.item !== null
            Flip {
                id: title
                text: root.item?.name ?? ""
                size: Math.max(34, Math.min(76, root.height * 0.066))
                maxWidth: parent.width - 190
                italic: false
            }
            Row {
                y: title.implicitHeight + 10
                spacing: 18
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: -5
                    Repeater {
                        model: root.item?.tones ?? []
                        Rectangle {
                            required property var modelData
                            required property int index
                            width: 26; height: 18
                            radius: 9; bottomRightRadius: 3
                            color: modelData
                            border { width: 1.5; color: root.wall }
                            z: -index
                            Behavior on color { ColorAnimation { duration: Motion.d(420 + 90 * index) } }
                        }
                    }
                }
                T {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "caption"; size: 13
                    color: Theme.ink2
                    width: Math.min(implicitWidth, foot.width - 140)
                    elide: Text.ElideRight
                    text: root.item ? `${root.item.width} × ${root.item.height}` + (root.item.collection ? `   ${root.item.collection}` : "") + (root.inUse ? "   En uso" : "") : ""
                }
            }
            Row {
                anchors.right: parent.right
                y: 6
                spacing: 14
                Item {
                    width: 40; height: 40
                    y: Math.min(14, title.implicitHeight - 50)
                    Glyph {
                        anchors.centerIn: parent
                        name: "heart"; size: 24
                        filled: root.favorite
                        color: root.favorite ? Theme.accent : like.hovered ? Theme.ink : Theme.ink3
                        scale: like.pressed ? 0.8 : 1
                        Behavior on scale { Move { ms: 420; curve: Motion.swing } }
                    }
                    Tap { id: like; onClicked: if (root.item) Wallpapers.toggleFavorite(root.item.path) }
                }
                Flip {
                    text: String(root.index + 1).padStart(2, "0")
                    size: title.size
                    italic: true
                    delay: 60
                }
                T { role: "caption"; size: 14; text: "de " + root.items.length; y: title.size * 0.62 }
            }
        }

        // ---------------------------------------------------------- tambor de colecciones (↑ ↓)
        Item {
            id: drum
            x: 40
            y: foot.y - 14
            width: foot.x - 70
            height: 116
            opacity: root.chrome
            visible: opacity > 0.01 && root.groups.length > 1 && width > 120
            property real turn: root.groupIndex
            Behavior on turn { Move { ms: 620 } }
            Repeater {
                model: root.groups
                T {
                    required property var modelData
                    required property int index
                    readonly property real off: index - drum.turn
                    visible: Math.abs(off) < 1.9
                    width: Math.min(implicitWidth, drum.width)
                    role: "serif"
                    size: 24
                    weight: 320
                    font.italic: Math.abs(off) < 0.5
                    text: modelData.name
                    color: Math.abs(off) < 0.5 ? Theme.ink : Theme.ink3
                    opacity: 1 - Math.min(1, Math.abs(off) * 0.52)
                    y: drum.height / 2 - height / 2 + Math.sin(Math.max(-1.5, Math.min(1.5, off * 0.8))) * 48
                    transform: Rotation { origin.y: 14; axis { x: 1; y: 0; z: 0 } angle: -46 * off }
                    Tap { onClicked: root.goGroup(parent.index - root.groupIndex) }
                }
            }
        }

        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 26 }
            spacing: 26
            opacity: root.chrome * 0.95
            visible: opacity > 0.01 && root.width > 1100
            Kbd { keys: "← →"; does: "Elegir" }
            Kbd { visible: root.groups.length > 1; keys: "↑ ↓"; does: "Colección" }
            Kbd { keys: "↵"; does: "Aplicar" }
            Kbd { keys: "Espacio"; does: "Probar sin cerrar" }
            Kbd { keys: "F"; does: "Favorito" }
            Kbd { keys: "Esc"; does: "Cerrar" }
        }

        // ---------------------------------------------------------- sin fondos
        Column {
            anchors.centerIn: parent
            spacing: 18
            visible: root.items.length === 0 && root.p > 0.5
            T { anchors.horizontalCenter: parent.horizontalCenter; role: "display"; text: Wallpapers.scanning ? "Abriendo la colección" : "Aún no hay fondos" }
            T {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !Wallpapers.scanning
                color: Theme.ink2
                text: "Guarda imágenes en " + (Wallpapers.directories[0] ? Config.tilde(Wallpapers.directories[0]) : "tu carpeta de fondos") + " o elige otra carpeta."
            }
            Button { anchors.horizontalCenter: parent.horizontalCenter; visible: !Wallpapers.scanning; kind: "solid"; icon: "folder"; text: "Elegir carpeta"; onClicked: Ui.settings("wallpapers") }
        }
    }
}
