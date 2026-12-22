pragma Singleton

// La paleta de la interfaz, sin lo que depende de Quickshell. El instalador copia aquí el bloque
// de shell/core/Theme.qml, para que haya una sola definición de cada color.
import QtQuick

Item {
    id: root
    property string mode: "dark"
    property real grain: 1
    property bool clock24: true
    readonly property bool dark: mode === "dark"
    // @compartido@

    // La entrada se abre antes que ninguna sesión: lleva su propia letra.
    FontLoader { source: "../fonts/Newsreader[opsz,wght].ttf" }
    FontLoader { source: "../fonts/Newsreader-Italic[opsz,wght].ttf" }
    FontLoader { source: "../fonts/HankenGrotesk[wght].ttf" }

    // «ground:#0f0c09 paper:#191512 …»
    function wear(look: var): void {
        mode = look.mode;
        grain = look.grain ? 1 : 0;
        clock24 = look.clock24;
        const colors = {};
        for (const pair of look.colors.split(" ")) {
            const [name, value] = pair.split(":");
            if (value)
                colors[name] = value;
        }
        use(colors);
    }
}
