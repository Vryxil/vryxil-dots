// Una conexión por cable.
import QtQuick
import Quickshell.Networking
import qs.core
import qs.design

Fold {
    id: root
    property var device
    readonly property bool linked: device?.connected ?? false
    readonly property int speed: device?.linkSpeed ?? 0
    icon: "ethernet"; title: "Cable"; lit: linked
    note: linked ? "Conectado" + (speed ? ` a ${speed >= 1000 ? speed / 1000 + " Gb/s" : speed + " Mb/s"}` : "") : device?.hasLink ? "Enchufado, sin conexión" : "Sin enchufar"
    noteColor: linked ? Theme.good : Theme.ink3
    able: device?.hasLink || linked
    foldable: able
    trailing: T { role: "mono"; size: 12; text: root.device?.name ?? ""; anchors.verticalCenter: parent.verticalCenter }
    onPressed: unfold()
    Column {
        width: parent.width; spacing: 14
        Details { width: parent.width; device: root.device?.name ?? ""; wanted: root.open && root.linked }
        Button {
            text: root.linked ? "Desconectar" : "Conectar"
            onClicked: root.linked ? root.device.disconnect() : root.device.network?.connect()
        }
    }
}
