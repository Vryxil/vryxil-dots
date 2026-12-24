// Notificaciones (SUPER + N). Cada aplicación es un sobre del abanico; el elegido se pone delante, se da la vuelta,
// se abre y deja salir su carta, con un aviso en cada pliego.
import QtQuick
import Quickshell
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "notifications"
    openMs: 1100
    closeMs: 520
    // Al cerrar queda leído lo que ya estaba al abrir. Lo llegado entretanto, solo si se ha llegado a mirar.
    property var waiting: []
    onOpenChanged: {
        Notifs.browsing = open;
        if (open) waiting = [...Notifs.history];
        else Notifs.read(waiting);
    }

    FocusScope {
        id: root
        focus: true
        readonly property real k: Math.max(0.8, Math.min(1.6, Math.min(width / 1240, height / 800)))
        readonly property real sw: width / k
        readonly property real sh: height / k

        // ------------------------------------------------ qué se mira
        // El más reciente, en el centro; los demás, a un lado y a otro. No cambian de sitio mientras se miran.
        property var order: []
        property string chosen: ""
        property string falling: ""             // sobre que se está tirando
        readonly property int active: Math.max(0, order.indexOf(chosen))
        readonly property var notes: Notifs.groups[chosen]?.notes ?? []
        property var current: null
        Component.onCompleted: { order = Notifs.senders.reduce((row, key, i) => i % 2 ? [key, ...row] : [...row, key], []); chosen = Notifs.senders[0] ?? ""; current = notes[0] ?? null; }
        Connections {
            target: Notifs
            function onSendersChanged(): void {
                const at = root.active, left = root.order.filter(k => Notifs.groups[k]);
                const next = [...left, ...Notifs.senders.filter(k => !left.includes(k))];
                if (next.join() !== root.order.join()) root.order = next;
                if (!next.includes(root.chosen)) root.chosen = next[Math.min(at, next.length - 1)] ?? "";
            }
        }
        property int line: 0                    // por dónde iba, para seguir ahí si se tira la que se lee
        onChosenChanged: { line = 0; current = notes[0] ?? null; settle.restart(); }
        onNotesChanged: { if (!notes.includes(current)) current = notes[Math.min(line, notes.length - 1)] ?? null; settle.restart(); }
        onCurrentChanged: line = Math.max(0, notes.indexOf(current))
        // Leído es abierto y a la vista un momento, no de paso.
        Timer { id: settle; running: overlay.open; interval: 1300; onTriggered: Notifs.read(root.notes) }

        function go(d: int): void { if (order.length) chosen = order[Math.max(0, Math.min(order.length - 1, active + d))]; }
        function turn(d: int): void { if (notes.length) current = notes[Math.max(0, Math.min(notes.length - 1, line + d))]; }
        function follow(n: var): void { if (Notifs.follow(n)) Ui.hide(); }
        // Un botón suele llevar a la aplicación: el menú se aparta para dejarla ver.
        function press(n: var, action: var): void { if (!action) return; Notifs.read([n]); action.invoke(); Ui.hide(); }
        function toss(): void { fan.itemAt(active)?.sheet?.toss(); }
        function tossAll(): void {
            if (!chosen || falling) return;
            if (!Motion.full) { Notifs.discard(notes); return; }
            falling = chosen;
            fall.restart();
        }
        function tossEverything(): void {
            if (!order.length) return;
            if (!Motion.full) { Notifs.clear(); return; }
            sweep.restart();
        }
        property real drop: 0
        SequentialAnimation {
            id: fall
            Move { target: root; property: "drop"; from: 0; to: 1; ms: 380; curve: Motion.fold }
            ScriptAction { script: { const notes = Notifs.groups[root.falling]?.notes ?? []; root.falling = ""; root.drop = 0; Notifs.discard(notes); } }
        }
        property real away: 0                   // todo el correo cae
        SequentialAnimation {
            id: sweep
            Move { target: root; property: "away"; from: 0; to: 1; ms: 520; curve: Motion.fold }
            ScriptAction { script: { Notifs.clear(); root.away = 0; } }
        }

        Keys.onPressed: e => {
            e.accepted = true;
            const shift = e.modifiers & Qt.ShiftModifier;
            if (e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) go(-1);
            else if (e.key === Qt.Key_Right || e.key === Qt.Key_Tab) go(1);
            else if (e.key === Qt.Key_Up) turn(-1);
            else if (e.key === Qt.Key_Down) turn(1);
            else if (e.key === Qt.Key_Home) turn(-99);
            else if (e.key === Qt.Key_End) turn(99);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) follow(current);
            else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) shift ? tossAll() : toss();
            else if (e.key === Qt.Key_D) Notifs.quiet = !Notifs.quiet;
            else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) press(current, Notifs.choices(current)[e.key - Qt.Key_1])
            else e.accepted = false;
        }

        // ------------------------------------------------ ritmo
        readonly property real enter: !Motion.full ? 1 : overlay.open ? 1 - Math.pow(1 - Math.min(1, overlay.progress / 0.5), 3) : sink * sink * (3 - 2 * sink)
        // Al cerrar, los sobres caen cuando la carta ya ha vuelto al suyo.
        readonly property real sink: Math.min(1, overlay.progress / 0.42)
        property bool ready: !Motion.full
        Timer { running: overlay.open; interval: Motion.d(230); onTriggered: root.ready = true }
        // Posición del abanico: gira hasta poner delante el elegido.
        property real turnTo: active
        Behavior on turnTo { enabled: Motion.full && root.ready; Move { ms: 620 } }

        WheelHandler {
            readonly property Steps steps: Steps { travel: 44; level: false }
            acceptedDevices: PointerDevice.AllDevices
            // De lado, sobres; arriba y abajo, avisos.
            onWheel: e => { const d = e.phase !== Qt.NoScrollPhase ? e.pixelDelta : e.angleDelta, side = Math.abs(d.x) > Math.abs(d.y), n = steps.take(e); if (n) side ? root.go(-n) : root.turn(-n); }
        }

        Item {
            id: desk
            width: root.sw; height: root.sh
            scale: root.k
            transformOrigin: Item.TopLeft
            opacity: Motion.full ? 1 : overlay.progress

            Repeater {
                id: fan
                model: ScriptModel { values: root.order }
                Item {
                    id: place
                    required property string modelData
                    required property int index
                    readonly property var group: Notifs.groups[modelData] ?? null
                    readonly property var last: group?.notes[0] ?? null
                    readonly property bool on: root.chosen === modelData
                    readonly property alias sheet: letter
                    // El color de «sin leer» no cambia mientras se mira.
                    property bool fresh: false
                    readonly property int waiting: group ? group.notes.filter(n => Notifs.fresh(n)).length : 0
                    onWaitingChanged: if (waiting || !on) fresh = waiting > 0
                    onOnChanged: if (!on) fresh = waiting > 0
                    Component.onCompleted: fresh = waiting > 0

                    readonly property color faint: Theme.mix(fresh ? Theme.bloomInk : Theme.ink, fresh ? Theme.bloom : Theme.raised, 0.25)
                    property real lift: on && root.ready && overlay.open ? 1 : 0
                    Behavior on lift { enabled: Motion.full; NumberAnimation { duration: Motion.d(place.on && overlay.open ? 1050 : 480) } }
                    function ease(t: real): real { return 1 - Math.pow(1 - Math.max(0, Math.min(1, t)), 3); }
                    readonly property real up: { const t = Math.max(0, Math.min(1, lift / 0.5)); return t * t * (3 - 2 * t); }

                    // Sobre el arco de un círculo muy grande, con hueco para el que está delante.
                    readonly property real d: index - root.turnTo
                    readonly property real angle: (d * 8.6 + Math.max(-1, Math.min(1, d)) * 11.6) * root.enter
                    readonly property real rad: angle * Math.PI / 180
                    property real near: tap.hovered && !on ? 1 : 0
                    Behavior on near { Move { ms: 300; curve: Motion.swing } }
                    readonly property real gone: root.falling === modelData ? root.drop : root.away
                    readonly property real cx: root.sw / 2 + 1500 * Math.sin(rad) * (1 - up)
                    readonly property real cy: (612 + 1500 * (1 - Math.cos(rad)) - 18 * near + 420 * (1 - root.enter)) * (1 - up) + (root.sh - 12) * up - 84 * Math.sin(Math.PI * up) + 620 * gone
                    x: cx - width / 2; y: cy - height / 2
                    width: 320 + 372 * up; height: width * 0.6625
                    rotation: angle * (1 - up) + 9 * gone
                    z: lift > 0 ? 200 + (on ? 1 : 0) : 100 - Math.abs(index - root.active)
                    visible: Math.abs(d) < 6

                    Tap { id: tap; enabled: !place.on; onClicked: root.chosen = place.modelData }
                    MouseArea { anchors.fill: parent; enabled: place.on }
                    Envelope {
                        anchors.fill: parent
                        lift: place.lift
                        fresh: place.fresh
                        hot: tap.hovered
                        name: place.group?.name ?? ""
                        icon: { Icons.stamp; const n = place.last; return n ? Icons.app([n.appIcon, n.desktopEntry, n.appName]) : ""; }
                        stamp: place.last ? Notifs.clock(place.last) : ""
                        caption: { const all = place.group?.notes.length ?? 0; return place.waiting ? `${place.waiting} sin leer` : all === 1 ? "1 aviso" : `${all} avisos`; }

                        Letter {
                            id: letter
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 520
                            visible: place.lift > 0.5
                            out: Motion.full ? place.ease((place.lift - 0.56) / 0.44) : place.lift
                            room: root.sh - 12 - place.height / 2 - 92
                            notes: place.lift > 0.4 || place.on ? place.group?.notes ?? [] : []
                            current: place.on ? root.current : place.group?.notes[0] ?? null
                            onPicked: n => root.current = n
                            onOpened: n => root.follow(n)
                            onPressed: (n, action) => root.press(n, action)
                            onThrown: n => Notifs.discard([n])
                        }
                        desk: [
                            Column {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 96
                                spacing: 9
                                T { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, 480); role: "title"; size: 30; font.italic: true; text: place.group?.name ?? ""; color: place.fresh ? Theme.bloomInk : Theme.ink }
                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 8
                                    Button { visible: Notifs.opens(root.current); implicitHeight: 34; focusable: false; icon: "external"; text: "Abrir"; onClicked: root.follow(root.current) }
                                    Button { implicitHeight: 34; focusable: false; icon: "trash"; text: root.notes.length > 1 ? "Descartar los " + root.notes.length : "Descartar"; onClicked: root.tossAll() }
                                }
                            },
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: place.height / 2 + 12 - 40
                                spacing: 20
                                Kbd { visible: root.order.length > 1; keys: "← →"; does: "sobres"; ink: place.faint }
                                Kbd { visible: root.notes.length > 1; keys: "↑ ↓"; does: "avisos"; ink: place.faint }
                                Kbd { visible: Notifs.opens(root.current); keys: "Intro"; does: "abrir"; ink: place.faint }
                                Kbd {
                                    keys: "Supr"; does: "descartar"
                                    ink: suprHover.hovered ? place.fresh ? Theme.bloomInk : Theme.ink : place.faint
                                    HoverHandler { id: suprHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: root.toss() }
                                }
                            }
                        ]
                    }
                }
            }

            // ------------------------------------------------ sin nada
            Item {
                id: nothing
                readonly property bool on: root.order.length === 0
                property real lift: on && root.ready && overlay.open ? 1 : 0
                Behavior on lift { enabled: Motion.full; NumberAnimation { duration: Motion.d(nothing.on && overlay.open ? 900 : 300) } }
                visible: on
                width: 380; height: width * 0.6625
                x: (root.sw - width) / 2; y: root.sh * 0.52 + 420 * (1 - root.enter)
                Envelope { anchors.fill: parent; lift: nothing.lift }
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -250; spacing: 8
                    opacity: Math.max(0, nothing.lift * 2 - 1)
                    T { anchors.horizontalCenter: parent.horizontalCenter; role: "display"; size: 46; font.italic: true; text: "Nada por leer"; color: Theme.veilInk }
                    T { anchors.horizontalCenter: parent.horizontalCenter; text: Notifs.quiet ? "Los avisos están callados: llegarán aquí sin interrumpirte." : "Lo que llegue te esperará aquí."; color: Theme.alpha(Theme.veilInk, 0.75) }
                }
            }

            // ------------------------------------------------ cabecera: el arco colgado de la casa
            Item {
                z: 400
                anchors.horizontalCenter: parent.horizontalCenter
                y: -90 * (1 - root.enter)
                width: 440; height: 62
                Sheet { anchors.fill: parent; anchors.topMargin: -40; elevation: 0.5; radii: Qt.vector4d(0, 0, 44, 44) }
                MouseArea { anchors.fill: parent }
                Button { x: 26; anchors.verticalCenter: parent.verticalCenter; focusable: false; kind: "quiet"; icon: Notifs.quiet ? "bell-off" : "bell"; current: Notifs.quiet; onClicked: Notifs.quiet = !Notifs.quiet }
                Column {
                    anchors.centerIn: parent
                    spacing: -1
                    T { anchors.horizontalCenter: parent.horizontalCenter; role: "serif"; size: 21; text: "Notificaciones" }
                    T { anchors.horizontalCenter: parent.horizontalCenter; role: "caption"; text: Notifs.quiet ? "No molestar" : Notifs.unread ? `${Notifs.unread} sin leer` : Notifs.history.length ? `${Notifs.history.length} guardadas` : "Ninguna" }
                }
                Button { anchors { right: parent.right; rightMargin: 26; verticalCenter: parent.verticalCenter } focusable: false; kind: "quiet"; icon: "trash"; enabled: root.order.length > 0; onClicked: root.tossEverything() }
            }
        }
    }
}
