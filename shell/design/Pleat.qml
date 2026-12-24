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
    property real head: 0               // franja que no se pliega, antes de la bisagra: la cabecera de una fila
    property real bleed: 0              // margen alrededor para que la sombra también se pliegue
    property real eaves: bleed          // el de arriba: 0 si cuelga del borde de la pantalla, para que no empiece a abrirse fuera
    property real strength: Theme.dark ? 0.85 : 0.55
    property bool still: false          // lo de dentro no cambia mientras se pliega: basta con dibujarlo una vez
    default property alias content: inner.data
    readonly property bool shut: progress <= 0.001
    readonly property bool folding: !shut && progress < 0.9995

    readonly property int faces: Math.max(1, Math.min(16, folds))       // el sombreador no lleva la cuenta de más
    readonly property int sides: hinge > 0.25 && hinge < 0.75 ? 2 : 1
    readonly property real paper: (vertical ? height : width) - head
    readonly property real face: paper / faces / sides
    // Lejos, y más cuanto más ancha es la cara: que se note el doblez y no la perspectiva.
    readonly property real camera: Math.max(width, height, face * 4.8) * 1.9
    // Los pliegues se estiran en cascada y el último acaba antes de tiempo. El recorrido se ajusta a él: de 0 a 1 siempre hay
    // algo moviéndose, tanto al abrir como al cerrar.
    readonly property real flat: (1 + stagger * (faces - 1) / faces) / (1 + stagger)

    // Hasta dónde llega el borde del papel, de 0 a 1. Lo que venga detrás se apoya en él: así una sección empuja a la siguiente.
    readonly property real reach: shut ? 0 : folding ? reachAt(progress) : 1
    // La misma cadena de bisagras que en pleat.vert.
    function reachAt(p: real): real {
        const run = p * flat * (1 + stagger);
        let length = 0, depth = 0;
        for (let i = 0; i < faces; i++) {
            const t = Math.max(0, Math.min(1, run - stagger * i / faces)), bend = Math.PI / 2 * (1 - t) * (1 - t) * (1 + t);
            length += Math.cos(bend);
            depth += (i % 2 ? -1 : 1) * Math.sin(bend);
        }
        return length / faces * camera / (camera + Math.max(0, depth) * face);
    }
    // Al revés: cuánto hay que desplegarlo para que llegue justo hasta ahí.
    function fit(share: real): real {
        if (share <= 0 || share >= 1) return share <= 0 ? 0 : 1;
        let low = 0, high = 1;
        for (let i = 0; i < 12; i++) {
            const half = (low + high) / 2;
            if (reachAt(half) < share) low = half; else high = half;
        }
        return high;
    }

    Item {
        id: inner
        anchors.fill: parent
        visible: !root.shut || root.head > 0
    }
    ShaderEffectSource {
        id: snapshot
        sourceItem: root.folding ? inner : null     // cerrada tampoco guarda ninguna textura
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
        visible: root.folding
        property var source: snapshot
        readonly property real progress: root.progress * root.flat
        readonly property real folds: root.faces
        readonly property real axis: root.vertical ? 1 : 0
        readonly property real hinge: root.hinge
        readonly property real stagger: root.stagger
        readonly property real camera: root.camera
        readonly property real strength: root.strength
        readonly property real head: root.head
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property vector2d rim: Qt.vector2d((root.vertical ? root.eaves : root.bleed) + root.head, root.bleed)
        readonly property int cells: root.faces * root.sides + 2        // una más a cada lado: la cabecera y los márgenes
        mesh: GridMesh { resolution: root.vertical ? Qt.size(1, sheet.cells) : Qt.size(sheet.cells, 1) }
        vertexShader: Qt.resolvedUrl("../shaders/pleat.vert.qsb")
        fragmentShader: Qt.resolvedUrl("../shaders/pleat.frag.qsb")
    }
}
