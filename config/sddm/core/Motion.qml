pragma Singleton

// Las mismas curvas que la interfaz. El instalador copia aquí el bloque de shell/core/Motion.qml.
import QtQuick

QtObject {
    // Quieto hasta saber quién entra: así los primeros colores no aparecen fundiéndose desde otros.
    property string level: "none"
    readonly property real slow: 1
    // @compartido@
}
