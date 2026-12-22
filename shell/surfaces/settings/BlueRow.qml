// Un dispositivo Bluetooth. Pulsarlo lo empareja, lo conecta o enseña qué se puede hacer con él.
import QtQuick
import Quickshell.Bluetooth
import qs.core
import qs.design

Fold {
    id: root
    property var device
    readonly property bool mine: (device?.paired || device?.bonded) ?? false
    readonly property bool linked: device?.connected ?? false
    readonly property bool busy: device?.state === BluetoothDeviceState.Connecting || device?.state === BluetoothDeviceState.Disconnecting
    readonly property bool pairing: Blue.working === device?.dbusPath || (device?.pairing ?? false)
    readonly property string fault: Blue.faults[device?.dbusPath] ?? ""

    arrives: true
    split: true
    foldable: mine
    lit: linked
    icon: Blue.glyph(device?.icon)
    title: device?.name ?? ""
    note: fault || (pairing ? "Emparejando…" : busy ? (device.state === BluetoothDeviceState.Connecting ? "Conectando…" : "Desconectando…") : linked ? "Conectado" : mine ? "Desconectado" : "Pulsa para emparejar")
    noteColor: fault ? Theme.warn : linked ? Theme.good : Theme.ink3
    trailing: Row {
        visible: root.device?.batteryAvailable ?? false
        spacing: 5
        anchors.verticalCenter: parent.verticalCenter
        Glyph { name: "battery"; size: 17; color: (root.device?.battery ?? 1) < 0.15 ? Theme.bad : Theme.ink3; anchors.verticalCenter: parent.verticalCenter }
        T { role: "label"; size: 12; color: Theme.ink2; text: Math.round((root.device?.battery ?? 0) * 100); anchors.verticalCenter: parent.verticalCenter }
    }
    onPressed: {
        if (busy || pairing) return;
        if (!mine) Blue.pair(device);
        else if (linked) unfold();
        else join();
    }
    // Quickshell no cuenta por qué falla una conexión: se nota porque vuelve a desconectado.
    property bool trying: false
    function join(): void { Blue.fault(device.dbusPath, ""); trying = true; device.connect(); }
    onLinkedChanged: if (linked) { trying = false; Blue.fault(device.dbusPath, ""); }
    onBusyChanged: if (!busy && trying && !linked) { trying = false; Blue.fault(device.dbusPath, "No responde. Comprueba que está encendido, cerca y sin usar por otro equipo."); }
    // Emparejado sin agente: falta darle confianza y conectarlo.
    onMineChanged: if (mine && !Blue.agent && Blue.working === device.dbusPath) { Blue.working = ""; device.trusted = true; join(); }

    Column {
        width: parent.width; spacing: 14
        PairQuestion { visible: !root.mine; width: parent.width; eager: Blue.working === root.device?.dbusPath; question: !root.mine && Blue.question?.device === root.device?.dbusPath ? Blue.question : null }
        Row {
            visible: root.mine
            spacing: 10
            Button { text: root.linked ? "Desconectar" : "Conectar"; kind: root.linked ? "plain" : "solid"; enabled: !root.busy; onClicked: root.linked ? root.device.disconnect() : root.join() }
            Button { kind: "danger"; text: "Olvidar"; onClicked: root.device.forget() }
        }
        Setting {
            visible: root.mine
            width: parent.width
            title: "Conectar solo"; note: "Al encenderlo o acercarlo."
            Toggle { checked: root.device?.trusted ?? false; onToggled: v => root.device.trusted = v }
        }
        Facts { visible: root.mine; width: parent.width; rows: [["Dirección", root.device?.address]] }
    }
}
