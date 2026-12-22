pragma Singleton

// Qué pantalla de Plissé está abierta. Solo una a la vez: abrir otra pliega la anterior.
import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root
    property string open: ""
    property string section: "display"      // sección de Ajustes
    property var screen: null               // pantalla donde se abre

    function focusedScreen(): var {
        const name = Hyprland.focusedMonitor?.name;
        return Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0] ?? null;
    }
    function show(name: string): void {
        screen = focusedScreen();
        open = name;
    }
    function toggle(name: string): void { open === name ? hide() : show(name); }
    function hide(): void { open = ""; }
    function settings(where: string): void {
        section = where;
        show("settings");
    }
}
