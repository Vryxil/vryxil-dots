// Despliega su contenido como una hoja plisada. Una vez lisa, y en reposo, el
// contenido se dibuja directamente: no queda ningún efecto activo.
import QtQuick
import qs.core

Item {
    id: root
    property real progress: 1
    property int folds: 4
    property bool vertical: true        // true: se abre hacia abajo; false: hacia un lado
    property real hinge: 0              // 0 principio, 0.5 centro, 1 final
    property real stagger: 0.7
    property real bleed: 0              // margen alrededor para que la sombra también se pliegue
    property real eaves: bleed          // el de arriba: 0 si cuelga del borde de la pantalla, para que no empiece a abrirse fuera
    property real strength: Theme.dark ? 0.85 : 0.55
    property bool still: false          // lo de dentro no cambia mientras se pliega: basta con dibujarlo una vez
    default property alias content: inner.data
    // Los pliegues se estiran en cascada y el último acaba antes de tiempo. El recorrido se ajusta a él: de 0 a 1 siempre hay
    // algo moviéndose, tanto al abrir como al cerrar.
    readonly property real flat: (1 + stagger * (folds - 1) / folds) / (1 + stagger)
    readonly property bool folding: progress < 0.9995

    Item {
        id: inner
        anchors.fill: parent
        visible: root.progress > 0.001
    }
    ShaderEffectSource {
        id: snapshot
        sourceItem: root.folding ? inner : null
        sourceRect: Qt.rect(-root.bleed, -root.eaves, root.width + root.bleed * 2, root.height + root.eaves + root.bleed)
        hideSource: root.folding
        live: !root.still
        onSourceItemChanged: if (sourceItem) scheduleUpdate()     // esa única vez hay que pedirla
        visible: false
        smooth: true
    }
    ShaderEffect {
        id: sheet
        anchors.fill: parent
        anchors.margins: -root.bleed
        anchors.topMargin: -root.eaves
        visible: root.folding && root.progress > 0.001
        property var source: snapshot
        readonly property real progress: Math.max(0, root.progress) * root.flat
        readonly property real folds: root.folds
        readonly property real axis: root.vertical ? 1 : 0
        readonly property real hinge: root.hinge
        readonly property real stagger: root.stagger
        readonly property real camera: Math.max(root.width, root.height) * 1.9
        readonly property real strength: root.strength
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property int cells: root.folds * (root.hinge > 0.2 && root.hinge < 0.8 ? 2 : 1)
        mesh: GridMesh { resolution: root.vertical ? Qt.size(1, sheet.cells) : Qt.size(sheet.cells, 1) }
        vertexShader: Qt.resolvedUrl("../shaders/pleat.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../shaders/pleat.frag.qsb")
    }
}
