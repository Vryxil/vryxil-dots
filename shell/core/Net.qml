pragma Singleton

// Resumen de la conexión para la barra y el tocador.
import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    readonly property var devices: Networking.devices?.values ?? []
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var network: wifi?.networks?.values.find(n => n.connected) ?? null
    readonly property bool connected: wired !== null || network !== null
    readonly property bool hasWifi: wifi !== null
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property string name: wired ? "Cable" : network ? network.name : wifiOn || !hasWifi ? "Sin conexión" : "Apagado"
    readonly property string icon: wired ? "ethernet" : network ? "wifi" : "wifi-off"
    function toggle(): void { Networking.wifiEnabled = !Networking.wifiEnabled; }
}
