pragma Singleton

// Gramática del movimiento. Todo el escritorio usa estas curvas y duraciones;
// ningún componente inventa las suyas.
import QtQuick
import Quickshell

Singleton {
    readonly property string level: Config.appearance.motion ?? "full"
    // >>> compartido con el tema de SDDM
    readonly property bool full: level === "full"       // plegados, perspectiva y parallax
    readonly property bool none: level === "none"

    // Duración efectiva según la preferencia. 0 deja los cambios instantáneos.
    function d(ms: int): int { return (full ? ms : none ? 0 : Math.min(180, Math.round(ms * 0.35))) * slow; }

    readonly property var unfold: [0.16, 1, 0.3, 1, 1, 1]           // llegar: rápido y muy asentado
    readonly property var fold: [0.6, 0.02, 0.8, 0.3, 1, 1]         // irse: coge impulso
    readonly property var glide: [0.4, 0, 0.1, 1, 1, 1]             // moverse de un sitio a otro
    readonly property var swing: [0.3, 1.5, 0.45, 1, 1, 1]          // pasarse un poco y volver
    readonly property var steady: [0, 0, 1, 1, 1, 1]                // desplegar: cada pliegue ya frena solo, y dos veces no se veía
    readonly property var gather: [0.12, 0.28, 0.62, 0.78, 1, 1]    // recoger: el último cede nada más pedirlo
    // <<< compartido
    // PLISSE_SLOW=8 ralentiza todo para revisar los gestos fotograma a fotograma.
    readonly property real slow: Number(Quickshell.env("PLISSE_SLOW")) || 1
}
