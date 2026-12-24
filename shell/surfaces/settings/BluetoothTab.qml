// Dispositivos Bluetooth: los tuyos y los que hay cerca.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.core
import qs.design

ColumnLayout {
    id: root
    required property var page
    spacing: 16
    property string unfolded: ""
    readonly property var mine: Blue.devices.filter(d => d.paired || d.bonded).sort((a, b) => b.connected - a.connected || a.name.localeCompare(b.name))
    // Sin nombre solo se vería una dirección; suelen ser balizas y no se pueden emparejar.
    readonly property var near: Blue.devices.filter(d => !d.paired && !d.bonded && d.deviceName).sort((a, b) => a.name.localeCompare(b.name))
    readonly property bool searching: Blue.adapter?.discovering ?? false
    readonly property var visitor: Blue.question && !near.some(d => d.dbusPath === Blue.question.device) ? Blue.question : null
    function unfold(path: string): void { unfolded = unfolded === path ? "" : path; }
    function search(on: bool): void {
        if (!Blue.adapter || !Blue.on || on === searching) return;
        Blue.adapter.discovering = on;
        on ? limit.restart() : limit.stop();
    }
    // Buscar entrecorta el sonido de unos auriculares: se hace al entrar solo si no hay nada conectado, y no dura siempre.
    function begin(): void { if (Blue.on && !Blue.linked.length) search(true); }
    Component.onCompleted: { Blue.open = true; begin(); }
    Component.onDestruction: { search(false); if (Blue.adapter?.discoverable) Blue.adapter.discoverable = false; Blue.open = false; }
    Connections { target: Blue; function onOnChanged(): void { wait.restart(); } }
    Timer { id: wait; interval: 600; onTriggered: root.begin() }
    Timer { id: limit; interval: 40000; onTriggered: root.search(false) }

    Heading {
        text: "Bluetooth"
        Toggle { visible: Blue.card; checked: Blue.on || Blue.turning; enabled: !Blue.turning; onToggled: v => Blue.set(v); Layout.topMargin: 6 }
    }
    T {
        visible: text !== ""
        role: "caption"; Layout.fillWidth: true; wrapMode: Text.WordWrap
        text: Link.data === null ? "" : !Blue.card ? "Este equipo no tiene Bluetooth, o su controlador no está cargado."
            : Blue.on ? "" : Blue.turning ? "Encendiendo…"
            : Blue.blocked ? "Está apagado con un interruptor o una tecla del equipo (suele ser Fn y un avión)."
            : !Link.bluetooth?.installed ? "Falta el paquete bluez. Instálalo y vuelve aquí: sudo pacman -S bluez python-gobject"
            : !Link.bluetooth?.ready ? "El servicio está parado. Al encenderlo se te pedirá la contraseña de administrador, solo esta vez."
            : Link.airplane ? "Apagado por el modo avión. Puedes encenderlo sin salir de él."
            : Link.bluetooth?.blocked && !Link.bluetooth.off ? "El sistema lo tiene bloqueado para ahorrar energía. Al encenderlo se desbloquea." : "Apagado. Seguirá así al reiniciar."
    }

    // Alguien quiere emparejarse con este equipo.
    Fold {
        id: visit
        visible: root.visitor !== null
        readonly property var device: Blue.devices.find(d => d.dbusPath === root.visitor?.device) ?? null
        icon: Blue.glyph(device?.icon); title: root.visitor?.name || device?.name || "Un dispositivo"; note: "Quiere emparejarse con este equipo."
        noteColor: Theme.warn; lit: true; open: true; able: false; foldable: false
        PairQuestion { width: parent.width; question: root.visitor }
    }

    Heading { visible: Blue.on; text: "Tus dispositivos" }
    T { visible: Blue.on && root.mine.length === 0; role: "caption"; text: "Aún no has emparejado ninguno." }
    ColumnLayout {
        visible: Blue.on && root.mine.length > 0
        Layout.fillWidth: true
        spacing: 8
        Repeater { model: ScriptModel { values: root.mine } BlueRow { required property var modelData; device: modelData; open: root.unfolded === modelData.dbusPath; onUnfold: root.unfold(modelData.dbusPath); onSettled: root.page.reveal(this) } }
    }

    Heading {
        visible: Blue.on; text: "Cerca"
        Button { kind: "quiet"; icon: root.searching ? "close" : "refresh"; text: root.searching ? "Parar" : "Buscar"; implicitHeight: 30; Layout.topMargin: 6; onClicked: root.search(!root.searching) }
    }
    T {
        visible: Blue.on && root.near.length === 0
        role: "caption"; Layout.fillWidth: true; wrapMode: Text.WordWrap
        text: root.searching ? "Buscando… Pon el dispositivo en modo de emparejamiento." : "Pulsa Buscar con el dispositivo en modo de emparejamiento."
    }
    ColumnLayout {
        visible: Blue.on && root.near.length > 0
        Layout.fillWidth: true
        spacing: 8
        Repeater { model: ScriptModel { values: root.near } BlueRow { required property var modelData; device: modelData; open: Blue.question?.device === modelData.dbusPath; onSettled: root.page.reveal(this) } }
    }
    Setting {
        visible: Blue.on
        title: "Visible para otros"; note: "Durante 3 minutos, para emparejar desde un teléfono u otro equipo."
        Toggle { checked: Blue.adapter?.discoverable ?? false; onToggled: v => { if (v) { Blue.adapter.pairable = true; Blue.adapter.discoverableTimeout = 180; } Blue.adapter.discoverable = v; } }
    }
    T {
        visible: Blue.on && Link.bluetooth !== null && !Link.bluetooth.agent
        role: "caption"; Layout.fillWidth: true; wrapMode: Text.WordWrap
        text: "Para emparejar teclados y teléfonos, que piden un código, instala python-gobject."
    }
}
