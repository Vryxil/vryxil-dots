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
    property bool trial: false              // hay una prueba de pantalla en curso

    function focusedScreen(): var {
        const name = Hyprland.focusedMonitor?.name;
        return Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0] ?? null;
    }
    // Si la pantalla en uso desaparece (se apagó o se desconectó), se pasa a otra.
    Connections {
        target: Quickshell
        function onScreensChanged(): void {
            if (root.open && !Quickshell.screens.includes(root.screen))
                root.screen = root.focusedScreen();
        }
    }
    function show(name: string): void {
        screen = focusedScreen();
        open = name;
    }
    function toggle(name: string): void { open === name ? hide() : show(name); }
    function hide(): void { open = ""; }
    property string part: ""                // pestaña dentro de la sección, si las tiene
    function settings(where: string, inside: var): void {
        section = where;
        part = inside ?? "";
        show("settings");
    }
}
