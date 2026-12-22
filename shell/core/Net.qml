pragma Singleton

// Resumen de la conexión para la barra y el tocador.
import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    readonly property var devices: Networking.devices?.values ?? []
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var networks: wifi?.networks?.values ?? []
    readonly property var network: networks.find(n => n.connected) ?? null
    readonly property bool portal: Networking.connectivity === NetworkConnectivity.Portal
    readonly property bool connected: wired !== null || network !== null
    readonly property bool hasWifi: wifi !== null
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property string name: wired ? "Cable" : network ? network.name : wifiOn || !hasWifi ? "Sin conexión" : "Apagado"
    readonly property string icon: wired ? "ethernet" : network ? "wifi" : "wifi-off"
    readonly property bool blocked: !Networking.wifiHardwareEnabled
    function toggle(): void { Networking.wifiEnabled = !Networking.wifiEnabled; }

    function open(n: var): bool { return n.security === WifiSecurityType.Open || n.security === WifiSecurityType.Owe; }
    // Las de empresa piden usuario o certificado: no basta una contraseña.
    function business(n: var): bool {
        return [WifiSecurityType.Wpa3SuiteB192, WifiSecurityType.Wpa2Eap, WifiSecurityType.WpaEap, WifiSecurityType.DynamicWep, WifiSecurityType.Leap].includes(n.security);
    }
    function guard(n: var): string {
        return ({ [WifiSecurityType.Open]: "Abierta", [WifiSecurityType.Owe]: "Abierta y cifrada", [WifiSecurityType.Sae]: "WPA3", [WifiSecurityType.Wpa2Psk]: "WPA2",
            [WifiSecurityType.WpaPsk]: "WPA", [WifiSecurityType.StaticWep]: "WEP", [WifiSecurityType.Wpa3SuiteB192]: "WPA3 de empresa", [WifiSecurityType.Wpa2Eap]: "WPA2 de empresa",
            [WifiSecurityType.WpaEap]: "WPA de empresa" })[n.security] ?? "Protegida";
    }
}
