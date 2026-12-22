// Dirección, puerta de enlace y velocidad de una conexión. Se piden al desplegar la fila.
import QtQuick
import Quickshell.Io
import qs.core
import qs.design

Facts {
    id: root
    property string device
    property bool wanted: false
    property var data: ({})
    readonly property string band: data.band ?? ""
    onWantedChanged: if (wanted) ask.running = true
    Component.onCompleted: if (wanted) ask.running = true
    rows: [["Dirección", data.address], ["Puerta de enlace", data.gateway], ["DNS", (data.dns ?? []).join(", ")], ["Banda", data.band], ["Velocidad", data.speed], ["IPv6", data.ipv6], ["MAC", data.mac]]
    Process {
        id: ask
        command: [Config.bin, "link", "details", root.device]
        stdout: StdioCollector { onStreamFinished: { try { root.data = JSON.parse(text); } catch (e) {} } }
    }
}
