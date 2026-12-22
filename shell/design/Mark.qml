// La marca: tres arcos plegados uno dentro de otro. `open` los separa.
import QtQuick
import QtQuick.Shapes
import qs.core

Item {
    id: root
    property real size: 24
    property real open: 1
    property color color: Theme.accent
    property color back: Theme.bloom
    implicitWidth: size
    implicitHeight: size

    Repeater {
        model: 3
        Shape {
            id: leaf
            required property int index
            readonly property real k: 1 - index * 0.3 * root.open
            width: root.size
            height: root.size
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                readonly property real w: root.size * 0.82 * leaf.k
                readonly property real h: root.size * 0.96 * (0.4 + 0.6 * leaf.k)
                readonly property real x0: (root.size - w) / 2
                readonly property real y1: root.size * 0.98
                strokeWidth: -1
                fillColor: [root.color, Theme.mix(root.color, root.back, 0.55), root.back][leaf.index]
                startX: x0; startY: y1
                PathLine { x: (root.size - root.size * 0.82 * leaf.k) / 2; y: root.size * 0.98 - root.size * 0.96 * (0.4 + 0.6 * leaf.k) + root.size * 0.41 * leaf.k }
                PathArc {
                    x: (root.size + root.size * 0.82 * leaf.k) / 2
                    y: root.size * 0.98 - root.size * 0.96 * (0.4 + 0.6 * leaf.k) + root.size * 0.41 * leaf.k
                    radiusX: root.size * 0.41 * leaf.k
                    radiusY: root.size * 0.41 * leaf.k
                }
                PathLine { x: (root.size + root.size * 0.82 * leaf.k) / 2; y: root.size * 0.98 }
            }
        }
    }
}
