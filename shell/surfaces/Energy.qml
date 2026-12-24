// Energía (SUPER + K). Un molinillo de papel: en Ahorro es un capullo, en Equilibrado se abre a medias y en
// Rendimiento se despliega entero y gira. A su lado, los tres perfiles plegados; el que está puesto se extiende.
import QtQuick
import Quickshell
import qs.core
import qs.design

Overlay {
    id: overlay
    name: "energy"
    openMs: 1150
    closeMs: 540
    onOpenChanged: if (open) Power.look()

    FocusScope {
        id: root
        focus: true
        readonly property var kinds: Power.kinds
        readonly property int active: kinds.indexOf(Power.profile)
        readonly property real power: active < 0 ? 0 : active / 2
        readonly property var says: ({
            saver: "El equipo se contiene. Menos calor, menos ruido y más batería.",
            balanced: "Rinde cuando hace falta y descansa cuando no. Lo de siempre, para el día a día.",
            performance: "Todo lo que da el equipo, a cambio de calor, ruido y batería."
        })
        // Cuánto sopla cada cambio: vueltas y lo que tarda en pararse.
        readonly property var winds: ({ saver: [-0.4, 1300], balanced: [0.9, 1500], performance: [2.6, 2300] })
        property int first: Math.max(0, active)
        readonly property bool lost: Power.state !== null && !Power.ready
        property bool copied: false
        onActiveChanged: if (active >= 0 && !priming) wheel.gust(...winds[kinds[active]])
        function go(d: int): void {
            for (let i = active + d; i >= 0 && i < kinds.length; i += d)
                if (Power.can(kinds[i])) { Power.choose(kinds[i]); return; }
        }
        function next(): void {
            const able = kinds.filter(k => Power.can(k));
            if (able.length) Power.choose(able[(able.indexOf(Power.profile) + 1) % able.length]);
        }
        function copy(): void { if (Power.excuse.command) { Quickshell.clipboardText = Power.excuse.command; copied = true; } }
        Keys.onPressed: e => {
            e.accepted = true;
            if (lost && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space)) copy();
            else if (e.key === Qt.Key_Up || e.key === Qt.Key_Left || e.key === Qt.Key_Backtab) go(-1);
            else if (e.key === Qt.Key_Down || e.key === Qt.Key_Right || e.key === Qt.Key_Tab) go(1);
            else if (e.key === Qt.Key_Space) next();
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Ui.hide();
            else if (e.key >= Qt.Key_1 && e.key < Qt.Key_1 + kinds.length) Power.choose(kinds[e.key - Qt.Key_1]);
            else e.accepted = false;
        }

        // ------------------------------------------------ ritmo
        // Al abrir, cada pieza tiene su momento; al cerrar se van a la vez, y la hoja la última.
        readonly property bool priming: overlay.progress < 0.003
        function phase(from: real, to: real): real {
            if (!Motion.full) return 1;
            const p = overlay.progress;
            if (!overlay.open) {
                const gone = from > 0 ? 0.35 + from * 0.4 : 0, out = Math.max(0, (p - gone) / (1 - gone));
                return out * out * (3 - 2 * out);
            }
            return 1 - Math.pow(1 - Math.max(0, Math.min(1, (p - from) / (to - from))), 4);
        }
        // La hoja recibe el tiempo tal cual: sus pliegues ya frenan solos. Al cerrar espera a quedarse vacía.
        function sheet(open: real, close: real): real { return !Motion.full ? 1 : Math.min(1, overlay.progress / (overlay.open ? open : close)); }
        // Antes del gesto se dibuja todo una vez, sin que se vea: letras y sombreadores quedan listos y no lo frenan.
        function shown(from: real, to: real): real { return priming ? 0.002 : phase(from, to); }
        function spring(from: real, to: real): real {
            if (!Motion.full || !overlay.open) return phase(from, to);
            const t = Math.max(0, Math.min(1, (overlay.progress - from) / (to - from))) - 1;
            return 1 + 2.2 * t * t * t + 1.2 * t * t;
        }

        // Un perfil. Plegado, su nombre y su molinillo en pequeño; puesto, qué hace.
        component Strip: Item {
            id: strip
            required property string modelData
            required property int index
            readonly property bool on: root.active === index
            readonly property bool able: Power.can(modelData) || !Power.ready
            readonly property real start: 0.26 + Math.abs(index - root.first) * 0.06
            property real openness: on ? 1 : 0
            Crease on openness { ms: 520 }
            property real glow: on ? 1 : 0             // el color contesta enseguida; el papel se toma lo suyo
            Behavior on glow { Move { ms: 240 } }
            width: 384; height: 60 + 64 * leaf.reach
            opacity: root.shown(start, start + 0.36)
            transform: Translate { x: root.priming ? 0 : -46 * (1 - root.phase(strip.start, strip.start + 0.45)) }
            scale: tap.pressed ? 0.985 : 1
            Behavior on scale { Move { ms: 260; curve: Motion.swing } }
            Pleat {
                id: leaf
                width: parent.width; height: 124
                head: 60
                progress: strip.openness
                folds: 2
                Sheet {
                    width: parent.width; height: 60 + 64 * Math.min(1, strip.openness * 5)
                    radii: Qt.vector4d(12, 12, 14 + 40 * strip.openness + (tap.hovered && !strip.on ? 10 : 0), 12)
                    color: Theme.mix(tap.hovered && strip.able ? Theme.raised : Theme.mix(Theme.paper, Theme.raised, 0.45), Theme.bloom, strip.glow)
                    border: Theme.mix(Theme.line, Theme.accent, strip.glow)
                    borderOpacity: 0.7
                    Behavior on color { enabled: strip.glow === 0; Tint {} }
                }
                Pinwheel {
                    id: mark
                    anchors.verticalCenter: name.verticalCenter
                    x: 8; radius: 19
                    power: strip.index / 2
                    asleep: !strip.able
                    opacity: strip.able ? 1 : 0.5
                }
                T {
                    id: name
                    x: 64; y: 15 + 2 * strip.glow
                    // Crece con la escala: cada cuerpo distinto de una letra variable es una fuente nueva, y se queda en memoria.
                    role: "serif"; size: 26; scale: 0.85 + 0.15 * strip.glow
                    transformOrigin: Item.Left
                    font.italic: strip.on
                    text: Power.names[strip.modelData]
                    color: strip.on ? Theme.bloomInk : !strip.able ? Theme.ink3 : tap.hovered ? Theme.ink : Theme.ink2
                    Behavior on color { Tint {} }
                }
                T {
                    visible: !strip.able
                    anchors { right: parent.right; rightMargin: 20; verticalCenter: name.verticalCenter }
                    role: "caption"; text: "Este equipo no lo ofrece"
                }
                T { visible: !leaf.shut; x: 64; y: 60; width: parent.width - 100; height: 44; wrapMode: Text.WordWrap; size: 13; color: Theme.bloomInk; opacity: 0.86; text: root.says[strip.modelData] }
            }
            Tap { id: tap; enabled: strip.able; onEntered: mark.gust(0.5, 900); onClicked: Power.choose(strip.modelData) }
        }

        Item {
            id: stage
            readonly property real k: Math.min(1.45, (root.width - 90) / width, (root.height - 90) / height)
            width: 900; height: 440
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: 12 * k
            scale: k
            opacity: Motion.full ? 1 : overlay.progress

            // La hoja sale de detrás del molinillo, como si al girar la desenrollara.
            Pleat {
                anchors.fill: parent
                progress: root.sheet(0.46, 0.7)
                vertical: false
                folds: 5
                stagger: 1.1
                bleed: 60
                Sheet { anchors.fill: parent; elevation: 1; radii: Qt.vector4d(16, 16, 120, 16); color: Theme.dark ? Theme.paper : Theme.mix(Theme.paper, Theme.bloom, 0.32) }
                MouseArea { anchors.fill: parent }
                // El palo entra por un corte de la hoja.
                Rectangle { x: 176; y: 412; width: 52; height: 3; radius: 1.5; color: Theme.alpha(Theme.shadow, Theme.dark ? 0.7 : 0.3) }
                Sheet { x: 197; y: 206; width: 10; height: 207; radii: Qt.vector4d(5, 5, 0, 0); color: Theme.mix(Theme.raised, Theme.ink3, Theme.dark ? 0.35 : 0.2); borderOpacity: 0.4 }
            }
            Pinwheel {
                id: wheel
                x: 202 - width / 2; y: 206 - height / 2
                radius: 222
                power: root.power
                asleep: !Power.ready
                grown: root.priming ? 1 : root.spring(0, 0.62)
                turn: root.priming ? 0 : -0.55 * (1 - root.phase(0, 0.95))
                opacity: root.shown(0, 0.10)
                MouseArea {
                    readonly property Steps wheel: Steps {}
                    anchors.centerIn: parent; width: 360; height: 360
                    hoverEnabled: true
                    cursorShape: Power.ready ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onEntered: if (overlay.progress === 1) wheel.parent.gust(0.12, 900)
                    onClicked: root.next()
                    onWheel: e => { const n = wheel.take(e); if (n) root.go(n > 0 ? 1 : -1); }
                }
            }

            Column {
                visible: !root.lost
                x: 478; y: 48
                spacing: 9
                Repeater { model: root.kinds; Strip {} }
            }
            // Sin nadie que lleve los perfiles, por qué y qué se puede hacer.
            Column {
                visible: root.lost
                x: 496; y: 96; width: 340
                spacing: 14
                opacity: root.shown(0.26, 0.62)
                T { width: parent.width; role: "title"; size: 27; font.italic: true; wrapMode: Text.WordWrap; text: Power.excuse.title }
                T { width: parent.width; wrapMode: Text.WordWrap; color: Theme.ink2; text: Power.excuse.text }
                T { visible: text !== ""; width: parent.width; role: "mono"; size: 12; wrapMode: Text.WrapAnywhere; color: Theme.ink; text: Power.excuse.command }
                Button { visible: Power.excuse.command !== ""; icon: "clipboard"; text: root.copied ? "Copiada" : "Copiar la orden"; onClicked: root.copy() }
            }
            Item {
                x: 496; y: 344; width: 330; height: 44
                opacity: root.shown(0.40, 0.78)
                T {
                    readonly property string text1: Power.failure || Power.slowed || (Power.holder ? `Lo mantiene ${Power.holder}` : "")
                    width: parent.width
                    role: "caption"; size: 13
                    text: text1 || Power.supply
                    color: Power.failure || Power.slowed ? Theme.bad : Theme.ink2
                }
                Row { visible: !root.lost; y: 27; spacing: 18; Kbd { keys: "↑ ↓"; does: "Cambiar" } Kbd { keys: "Esc"; does: "Cerrar" } }
            }
        }
    }
}
