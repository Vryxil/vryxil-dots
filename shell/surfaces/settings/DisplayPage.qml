// Pantalla y monitores. Se edita un borrador; nada se aplica hasta «Probar cambios»,
// y si no se confirma en 15 segundos el guardián lo deshace.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.core
import qs.design

Page {
    id: root
    title: "Pantalla"
    property var actual: []             // lo que hay ahora
    property var draft: []              // lo que se está preparando
    property int at: 0
    property string error: ""
    readonly property var m: draft[at] ?? null
    readonly property bool dirty: JSON.stringify(draft.map(slim)) !== JSON.stringify(actual.map(slim))
    lead: actual.length === 0 ? "" : actual.length === 1 ? actual[0].label : `${actual.length} pantallas conectadas. Arrástralas para colocarlas.`

    readonly property var fields: ["output", "enabled", "width", "height", "hz", "x", "y", "scale", "transform", "vrr", "bitdepth", "range", "mirror"]
    function slim(x: var): var { const o = {}; for (const f of fields) o[f] = x[f]; return o; }
    function copy(list: var): var { return JSON.parse(JSON.stringify(list)); }
    function load(): void { lister.running = true; }
    property bool early: false          // se enseña lo de la última vez y aún no se ha confirmado
    Component.onCompleted: {
        if (Known.monitors.length) { early = true; actual = Known.monitors; draft = copy(actual); }
        load();
        Brightness.refreshSoon();
    }
    readonly property var lamp: Brightness.of(m?.output ?? "")
    Connections { target: Ui; function onTrialChanged(): void { if (!Ui.trial) settle.restart(); } }
    Connections { target: Quickshell; function onScreensChanged(): void { if (!root.dirty) settle.restart(); } }
    Timer { id: settle; interval: 900; onTriggered: root.load() }       // Hyprland tarda un par de fotogramas en asentarse

    function change(values: var): void {
        const next = copy(draft);
        Object.assign(next[at], values);
        const x = next[at];
        const allowed = x.scales[`${x.width}x${x.height}`] ?? [1];
        // Al cambiar de resolución se conserva la escala más parecida que siga siendo válida.
        x.scale = allowed.reduce((a, b) => Math.abs(b - x.scale) < Math.abs(a - x.scale) ? b : a, allowed[0] ?? 1);
        draft = tidy(next, at);
        error = "";
    }
    function logical(x: var): var {
        const w = Math.round(x.width / x.scale), h = Math.round(x.height / x.scale);
        return x.transform % 2 ? { w: h, h: w } : { w: w, h: h };
    }
    function placed(x: var): bool { return x.enabled && !x.mirror; }
    // Junta las pantallas sin huecos ni solapes, moviendo solo lo imprescindible, y lleva el origen a 0,0.
    function tidy(list: var, moved: int): var {
        const on = list.filter(placed);
        const overlap = (a, b) => { const A = logical(a), B = logical(b); return a.x < b.x + B.w && b.x < a.x + A.w && a.y < b.y + B.h && b.y < a.y + A.h; };
        const touches = (a, b) => { const A = logical(a), B = logical(b);
            const h = a.x <= b.x + B.w && b.x <= a.x + A.w, v = a.y <= b.y + B.h && b.y <= a.y + A.h; return h && v; };
        const stay = on.filter(x => x !== list[moved]).sort((a, b) => a.x - b.x || a.y - b.y);
        const order = placed(list[moved] ?? { enabled: false }) ? [...stay, list[moved]] : stay;
        const done = [];
        for (const x of order) {
            const X = logical(x);
            if (done.length && (done.some(d => overlap(x, d)) || !done.some(d => touches(x, d)))) {
                let best = null;
                for (const d of done) {
                    const D = logical(d);
                    const cy = Math.max(d.y - X.h + 40, Math.min(d.y + D.h - 40, snap(x.y, [d.y, d.y + D.h - X.h, d.y + (D.h - X.h) / 2])));
                    const cx = Math.max(d.x - X.w + 40, Math.min(d.x + D.w - 40, snap(x.x, [d.x, d.x + D.w - X.w, d.x + (D.w - X.w) / 2])));
                    for (const c of [{ x: d.x + D.w, y: cy }, { x: d.x - X.w, y: cy }, { x: cx, y: d.y + D.h }, { x: cx, y: d.y - X.h }]) {
                        const t = Object.assign({}, x, { x: Math.round(c.x), y: Math.round(c.y) });
                        const cost = Math.hypot(t.x - x.x, t.y - x.y);
                        if (!done.some(o => overlap(t, o)) && (!best || cost < best.cost)) best = { x: t.x, y: t.y, cost: cost };
                    }
                }
                if (best) { x.x = best.x; x.y = best.y; }
            }
            done.push(x);
        }
        if (on.length) {
            const mx = Math.min(...on.map(x => x.x)), my = Math.min(...on.map(x => x.y));
            on.forEach(x => { x.x -= mx; x.y -= my; });
        }
        return list;
    }
    function snap(v: real, marks: var): real {
        const near = marks.reduce((a, b) => Math.abs(b - v) < Math.abs(a - v) ? b : a);
        return Math.abs(near - v) < 140 ? near : v;
    }

    Process {
        id: lister
        command: [Config.bin, "display", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const now = JSON.parse(text).monitors, same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
                    // Si ya se estaba cambiando algo, se respeta, salvo que las pantallas sean otras.
                    const keep = root.early && root.dirty && same(now.map(x => x.output), root.actual.map(x => x.output));
                    root.early = false;
                    Known.monitors = now;
                    if (!same(root.actual, now)) root.actual = now;
                    if (!keep && !same(root.draft, now)) root.draft = root.copy(now);
                    root.at = Math.min(root.at, root.draft.length - 1);
                    root.error = "";
                } catch (e) {}
            }
        }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim().replace(/^plisse: /, "") }
    }
    Process {
        id: tryer
        stderr: StdioCollector { onStreamFinished: if (text.trim()) root.error = text.trim().replace(/^plisse: /, "") }
    }

    // ---------------------------------------------------------------- mapa
    Item {
        id: map
        Layout.fillWidth: true
        implicitHeight: 236
        property bool settled: false        // la primera colocación no se anima
        Timer { running: root.draft.length > 0 && !map.settled; interval: 120; onTriggered: map.settled = true }
        readonly property var shown: root.draft.filter(root.placed)
        readonly property real spanW: Math.max(1, ...shown.map(x => x.x + root.logical(x).w))
        readonly property real spanH: Math.max(1, ...shown.map(x => x.y + root.logical(x).h))
        readonly property real k: Math.min((width - 90) / spanW, (height - 50) / spanH, 0.12)
        Sheet { anchors.fill: parent; color: Theme.sunken; radius: 12; petal: 34 }
        Repeater {
            model: root.draft.length
            Item {
                id: screen
                required property int index
                readonly property var info: root.draft[index]
                readonly property var size: root.logical(info)
                readonly property bool chosen: root.at === index
                visible: root.placed(info)
                x: (map.width - map.spanW * map.k) / 2 + info.x * map.k
                y: (map.height - map.spanH * map.k) / 2 + info.y * map.k
                width: size.w * map.k
                height: size.h * map.k
                z: grab.active ? 5 : chosen ? 2 : 1
                scale: grab.active ? 1.04 : 1
                activeFocusOnTab: true
                onActiveFocusChanged: if (activeFocus) root.at = index
                Behavior on x { enabled: !grab.active && map.settled; Move { ms: 460; curve: Motion.swing } }
                Behavior on y { enabled: !grab.active && map.settled; Move { ms: 460; curve: Motion.swing } }
                Behavior on width { Move { ms: 460 } }
                Behavior on height { Move { ms: 460 } }
                Behavior on scale { Move { ms: 260 } }
                Sheet {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: 7
                    petal: screen.chosen ? 24 : 12
                    color: Theme.raised
                    elevation: grab.active ? 0.6 : 0.2
                    border: screen.chosen ? Theme.accent : Theme.line
                    borderOpacity: 1
                    Behavior on petal { Move { ms: 380; curve: Motion.swing } }
                }
                Masked {
                    anchors.fill: parent
                    anchors.margins: 4
                    radii: Qt.vector4d(5, 5, screen.chosen ? 22 : 10, 5)
                    decode: 480
                    opacity: 0.92
                    source: Wallpapers.current.preview ? "file://" + Wallpapers.current.preview : ""
                }
                Sheet {
                    anchors { left: parent.left; bottom: parent.bottom; margins: 9 }
                    width: Math.min(parent.width - 18, tag.implicitWidth + 18)
                    height: 22
                    radius: 5; petal: 10
                    T { id: tag; anchors.fill: parent; anchors.leftMargin: 9; verticalAlignment: Text.AlignVCenter; role: "label"; size: 11; text: screen.info.output }
                }
                TapHandler { onTapped: { root.at = screen.index; screen.forceActiveFocus(); } }
                HoverHandler { cursorShape: Qt.OpenHandCursor }
                DragHandler {
                    id: grab
                    enabled: map.shown.length > 1
                    onActiveChanged: {
                        if (active) { root.at = screen.index; return; }
                        const next = root.copy(root.draft);
                        next[screen.index].x = Math.round((screen.x - (map.width - map.spanW * map.k) / 2) / map.k);
                        next[screen.index].y = Math.round((screen.y - (map.height - map.spanH * map.k) / 2) / map.k);
                        root.draft = root.tidy(next, screen.index);
                        // El arrastre rompe el enlace de posición; se repone.
                        screen.x = Qt.binding(() => (map.width - map.spanW * map.k) / 2 + screen.info.x * map.k);
                        screen.y = Qt.binding(() => (map.height - map.spanH * map.k) / 2 + screen.info.y * map.k);
                    }
                }
            }
        }
        // Las apagadas o duplicadas no ocupan sitio, pero siguen a mano.
        Row {
            anchors { left: parent.left; bottom: parent.bottom; margins: 12 }
            spacing: 6
            Repeater {
                model: root.draft.length
                Button {
                    required property int index
                    readonly property var info: root.draft[index]
                    visible: !root.placed(info)
                    implicitHeight: 30
                    text: info.output + (info.enabled ? ` duplica ${info.mirror}` : " apagada")
                    current: root.at === index
                    onClicked: root.at = index
                }
            }
        }
        T {
            anchors.centerIn: parent
            visible: root.draft.length === 0
            color: Theme.ink2
            text: root.error || "Leyendo las pantallas…"
        }
    }

    // ---------------------------------------------------------------- opciones de la elegida
    RowLayout {
        visible: root.m !== null
        Layout.topMargin: 4
        spacing: 12
        T { role: "serif"; size: 22; font.italic: true; text: root.m?.output ?? "" }
        T { role: "caption"; size: 13; text: (root.m?.label ?? "") + ((root.m?.physical?.[0] ?? 0) > 0 ? `, ${(Math.hypot(root.m.physical[0], root.m.physical[1]) / 25.4).toFixed(1)}″` : ""); Layout.fillWidth: true; Layout.topMargin: 6 }
        T { role: "label"; color: Theme.ink2; text: root.m?.enabled ? "Encendida" : "Apagada" }
        Toggle {
            checked: root.m?.enabled ?? false
            enabled: !(root.m?.enabled && map.shown.length <= 1 && root.placed(root.m))
            onToggled: v => root.change({ enabled: v })
        }
    }
    // El brillo no pasa por «Probar cambios»: se ve al momento y no puede dejarte sin imagen.
    Setting {
        visible: (root.m?.enabled ?? false) && root.lamp !== null
        title: "Brillo"
        note: root.lamp?.ready ? "" : root.lamp?.why || "Preguntando al monitor…"
        RowLayout {
            visible: root.lamp?.ready ?? false
            spacing: 14
            Pleats { shy: true; implicitWidth: 236; count: 24; step: root.lamp?.step ?? 0.05; value: root.lamp?.value ?? 0; onMoved: v => Brightness.set(root.lamp, v) }
            T { Layout.preferredWidth: 34; horizontalAlignment: Text.AlignRight; role: "serif"; size: 18; text: Math.round((root.lamp?.value ?? 0) * 100) }
        }
    }
    Setting {
        visible: root.m?.enabled ?? false
        title: "Resolución y frecuencia"
        Row {
            spacing: 8
            Picker {
                width: 170
                readonly property var sizes: [...new Set((root.m?.modes ?? []).map(x => `${x.width}x${x.height}`))]
                options: sizes.map(s => ({ value: s, label: s.replace("x", " × "), note: s === sizes[0] ? "Máxima" : "" }))
                value: root.m ? `${root.m.width}x${root.m.height}` : ""
                onPicked: v => {
                    const [w, h] = v.split("x").map(Number);
                    const rates = root.m.modes.filter(x => x.width === w && x.height === h).map(x => x.hz);
                    root.change({ width: w, height: h, hz: rates.includes(root.m.hz) ? root.m.hz : Math.max(...rates) });
                }
            }
            Picker {
                width: 130
                options: (root.m?.modes ?? []).filter(x => x.width === root.m.width && x.height === root.m.height).map(x => ({ value: x.hz, label: x.hz + " Hz" }))
                value: root.m?.hz
                onPicked: v => root.change({ hz: v })
            }
        }
    }
    Setting {
        visible: root.m?.enabled ?? false
        title: "Escala"
        note: root.m ? `Equivale a ${root.logical(root.m).w} × ${root.logical(root.m).h}. Solo aparecen las escalas que Hyprland admite sin píxeles partidos.` : ""
        Picker {
            width: 130
            options: root.m ? (root.m.scales[`${root.m.width}x${root.m.height}`] ?? []).filter(s => s >= 0.75).map(s => ({ value: s, label: Math.round(s * 1000) / 10 + " %" })) : []
            value: root.m?.scale
            onPicked: v => root.change({ scale: v })
        }
    }
    Setting {
        visible: root.m?.enabled ?? false
        title: "Orientación"
        Choice {
            value: root.m?.transform ?? 0
            options: [{ value: 0, label: "Normal" }, { value: 1, label: "90°" }, { value: 2, label: "180°" }, { value: 3, label: "270°" }]
            onPicked: v => root.change({ transform: v })
        }
    }
    Setting {
        visible: (root.m?.enabled ?? false) && root.draft.length > 1
        title: "Duplicar"
        Picker {
            width: 220
            options: [{ value: "", label: "No duplicar" }, ...root.draft.filter((x, i) => i !== root.at && root.placed(x)).map(x => ({ value: x.output, label: "Misma imagen que " + x.output }))]
            value: root.m?.mirror ?? ""
            onPicked: v => root.change({ mirror: v })
        }
    }
    Setting {
        visible: root.m?.enabled ?? false
        title: "Frecuencia variable"
        // Lo elegido y lo que ocurre ahora son cosas distintas: se cuentan las dos.
        note: {
            const now = root.actual[root.at], picked = root.m?.vrr ?? 0;
            if (!now)
                return "";
            if (now.vrrRefusal)
                return (picked ? "Elegida, pero ahora no tiene efecto. " : "") + now.vrrRefusal;
            if (picked !== now.vrr)
                return "Evita saltos en juegos y vídeo.";
            return picked === 1 ? (now.vrrLive ? "Encendida ahora." : "Elegida, pero Hyprland no ha podido encenderla.")
                 : picked > 1 ? (now.vrrLive ? "Encendida ahora." : "Se encenderá cuando una ventana ocupe toda la pantalla.")
                 : now.vrrLive ? "Encendida ahora por otra regla, quizá de tu user.lua." : "Evita saltos en juegos y vídeo.";
        }
        Choice {
            value: root.m?.vrr ?? 0
            options: [{ value: 0, label: "No" }, { value: 1, label: "Siempre" }, { value: 2, label: "A pantalla completa" }]
            onPicked: v => root.change({ vrr: v })
        }
    }
    Setting {
        visible: root.m?.enabled ?? false
        title: "Profundidad de color"
        note: {
            const now = root.actual[root.at], picked = root.m?.bitdepth ?? 8;
            if (!now)
                return "";
            if (picked === now.bitdepth && picked !== now.bitdepthLive)
                return picked === 10 ? "Elegidos 10, pero la pantalla no los ha aceptado: sigue en 8." : "Ahora está en 10 por otra regla, quizá de tu user.lua.";
            if (picked === 10)
                return now.deepColour === false ? "Esta pantalla no declara 10 bits: puedes elegirlos, pero no notarás diferencia." : "Degradados más finos. Algunos programas de captura antiguos no lo entienden.";
            return now.deepColour ? "Esta pantalla declara 10 bits: con ellos los degradados son más finos." : "";
        }
        Choice {
            value: root.m?.bitdepth ?? 8
            options: [{ value: 8, label: "8 bits" }, { value: 10, label: "10 bits" }]
            onPicked: v => root.change({ bitdepth: v })
        }
    }
    Setting {
        visible: root.m?.enabled ?? false
        title: "Rango RGB"
        note: {
            const now = root.actual[root.at], picked = root.m?.range ?? "auto";
            if (!now || now.rangeRefusal)
                return now?.rangeRefusal ?? "";
            if (picked === now.range && picked !== now.rangeLive)
                return "Elegido, pero la gráfica usa otro. Se volverá a poner al iniciar sesión.";
            return { auto: "Decide la gráfica. Si el negro se ve gris, prueba «Completo».",
                     full: "De 0 a 255, lo normal en un monitor. Si las sombras se empastan en negro, prueba «Limitado».",
                     limited: "De 16 a 235, lo normal en un televisor. Si el negro se ve gris, prueba «Completo»." }[picked];
        }
        Choice {
            visible: !(root.actual[root.at]?.rangeRefusal ?? "x")
            value: root.m?.range ?? "auto"
            options: [{ value: "auto", label: "Automático" }, { value: "full", label: "Completo" }, { value: "limited", label: "Limitado" }]
            onPicked: v => root.change({ range: v })
        }
    }

    footer: RowLayout {
        width: parent.width
        spacing: 8
        T {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            role: "caption"; size: 13
            color: root.error ? Theme.bad : Theme.ink3
            text: root.error || (root.dirty ? "Tendrás 15 segundos para confirmar. Si no ves nada, todo vuelve a como estaba." : "")
        }
        Button { visible: root.dirty; text: "Descartar"; onClicked: { root.draft = root.copy(root.actual); root.error = ""; } }
        Button {
            text: "Probar cambios"; kind: "solid"; enabled: root.dirty && !tryer.running && !Ui.trial
            onClicked: { root.error = ""; tryer.exec([Config.bin, "display", "try", JSON.stringify(root.draft.map(root.slim))]); }
        }
    }
}
