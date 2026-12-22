pragma Singleton

// Resumen de la conexión para la barra y el tocador.
import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    readonly property var devices: Networking.devices?.values ?? []
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var cords: devices.filter(d => d.type === DeviceType.Wired)
    readonly property var wired: cords.find(d => d.connected) ?? null
    // El cable que se puede manejar: el que está en uso o, si no hay, el que está enchufado.
    readonly property var cord: wired ?? cords.find(d => d.hasLink) ?? null
    readonly property var networks: wifi?.networks?.values ?? []
    readonly property var network: networks.find(n => n.connected) ?? null
    readonly property bool portal: Networking.connectivity === NetworkConnectivity.Portal
    readonly property bool connected: wired !== null || network !== null
    readonly property bool hasWifi: wifi !== null
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property string name: wired ? "Cable" : network ? network.name : wifiOn || !hasWifi ? "Sin conexión" : "Apagado"
    readonly property string icon: wired ? "ethernet" : network ? "wifi" : hasWifi || cords.length === 0 ? "wifi-off" : "ethernet-off"
    readonly property bool blocked: !Networking.wifiHardwareEnabled
    readonly property bool wiring: cord?.network?.stateChanging ?? false
    function toggle(): void { Networking.wifiEnabled = !Networking.wifiEnabled; }
    function toggleCord(): void {
        if (cord?.connected) cord.disconnect();
        else cord?.network?.connect();
    }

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
