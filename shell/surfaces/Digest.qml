// Al salir de la pantalla completa o desbloquear: cuántos avisos han esperado y de quién. Un papel que cuelga de su
// cabecera y se despliega en acordeón, un pliegue por aplicación.
import QtQuick
import Quickshell.Widgets
import qs.core
import qs.design

Item {
    id: root
    readonly property int head: 74
    readonly property int pleat: 48
    readonly property var senders: {
        const found = {};
        for (const n of Notifs.digest) {
            const key = Notifs.keyOf(n);
            if (!found[key]) found[key] = { name: n.appName || "Aviso", last: n, count: 0 };
            found[key].count++;
        }
        return Object.values(found);
    }
    // Tres pliegues. Si no caben todas, el último las junta.
    readonly property var rows: senders.length <= 3 ? senders : [...senders.slice(0, 2),
        { name: `${senders.length - 2} aplicaciones más`, last: null, count: senders.slice(2).reduce((n, s) => n + s.count, 0), who: senders.slice(2).map(s => s.name).join(", ") }]
    implicitHeight: head + pleat * rows.length

    // Todo el gesto sale de este valor: la cabecera cae primero y cada pliegue tira del siguiente.
    property real open: Motion.none ? 1 : 0
    property bool leaving: false
    NumberAnimation on open { id: enter; running: !Motion.none; to: 1; duration: Motion.d(1150) }
    SequentialAnimation {
        id: leave
        Move { target: root; property: "open"; to: 0; ms: 380; curve: Motion.fold }
        ScriptAction { script: Notifs.told = [] }
    }
    function retire(): void { enter.stop(); leaving = true; leave.restart(); }
    function part(from: real, to: real): real { const t = Math.max(0, Math.min(1, (open - from) / (to - from))); return leaving ? t : 1 - Math.pow(1 - t, 4); }
    readonly property real fall: Motion.full ? part(0, 0.45) : 1
    opacity: Motion.full ? Math.min(1, open * 14) : open
    // Al llegar se pasa un poco y vuelve, como los demás avisos.
    transform: Rotation { origin.x: root.width / 2; origin.y: 0; axis { x: 1; y: 0; z: 0 } angle: -84 * (1 - root.fall) }

    Timer { running: !hover.hovered && !root.leaving; interval: 10000; onTriggered: root.retire() }
    HoverHandler { id: hover }
    Tap {
        id: tap
        z: -1
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => { if (e.button === Qt.LeftButton) Ui.show("notifications"); else root.retire(); }      // el menú ya lo recoge
    }

    // ------------------------------------------------ el papel
    // Un solo papel: la cabecera cuelga plana y debajo hay un pliegue por aplicación, cada uno sujeto al anterior.
    Pleat {
        id: paper
        width: parent.width
        height: root.head + root.pleat * root.rows.length
        head: root.head
        folds: root.rows.length
        bleed: 40
        progress: Motion.full ? Math.max(0, Math.min(1, (root.open - 0.16) / 0.72)) : 1
        Sheet {
            anchors.fill: parent
            anchors.bottomMargin: (1 - Math.min(1, paper.progress * 5)) * root.pleat * root.rows.length
            elevation: 0.5
            radii: Qt.vector4d(11, 11, 28, 11)
            borderOpacity: 0.7
        }
        Repeater {
            model: root.rows
            Item {
                id: strip
                required property var modelData
                required property int index
                y: root.head + root.pleat * index
                width: root.width; height: root.pleat
                visible: !paper.shut
                Rectangle { x: 16; width: parent.width - 32; height: 1; visible: strip.index > 0; color: Theme.line; opacity: 0.7 }
                Item {
                    x: 18; anchors.verticalCenter: parent.verticalCenter
                    width: 24; height: 24
                    readonly property string icon: { Icons.stamp; const n = strip.modelData.last; return n ? Icons.app([n.appIcon, n.desktopEntry, n.appName]) : ""; }
                    IconImage { anchors.fill: parent; visible: parent.icon !== ""; source: parent.icon }
                    Glyph { anchors.centerIn: parent; visible: parent.icon === ""; name: strip.modelData.last ? "bell" : "mail"; size: 20; color: Theme.accent }
                }
                Column {
                    anchors { left: parent.left; right: count.left; leftMargin: 56; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: -1
                    T { width: parent.width; role: "label"; text: strip.modelData.name }
                    T { width: parent.width; role: "caption"; text: strip.modelData.last?.summary ?? strip.modelData.who ?? "" }
                }
                T { id: count; anchors { right: parent.right; rightMargin: 22; verticalCenter: parent.verticalCenter } role: "serif"; size: 19; weight: 420; color: Theme.ink2; text: strip.modelData.count }
            }
        }

        // ------------------------------------------------ cabecera, del color de la carta que cuelga en la barra
        Sheet {
            width: parent.width; height: root.head
            color: tap.hovered ? Theme.mix(Theme.accent, Theme.ink, 0.1) : Theme.accent
            border: Theme.accent
            radii: Qt.vector4d(11, 11, 0, 0)
            Behavior on color { Tint {} }
            Flip { id: number; x: 20; anchors.verticalCenter: parent.verticalCenter; size: 46; weight: 300; color: Theme.accentInk; text: Notifs.digest.length }
            Column {
                anchors { left: number.right; right: parent.right; leftMargin: 14; rightMargin: 18; verticalCenter: parent.verticalCenter }
                T { width: parent.width; role: "serif"; size: 20; weight: 420; color: Theme.accentInk; text: "avisos sin leer" }
                T { width: parent.width; role: "caption"; color: Theme.mix(Theme.accentInk, Theme.accent, 0.2); text: Notifs.away ? "Han esperado a que desbloquearas" : "Han esperado a que salieras de pantalla completa" }
            }
        }
    }
}
