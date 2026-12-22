// Desplazamiento vertical con un indicador que solo aparece al moverse.
import QtQuick
import qs.core

Flickable {
    id: root
    contentWidth: width
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    function reveal(item: Item): void {
        const y = item.mapToItem(contentItem, 0, 0).y;
        if (y < contentY + 20) contentY = Math.max(0, y - 40);
        else if (y + item.height > contentY + height - 20) contentY = Math.min(contentHeight - height, y + item.height - height + 40);
    }
    Behavior on contentY { enabled: !root.moving && !root.dragging; Move { ms: 380 } }
    WheelHandler {
        onWheel: e => {
            const max = Math.max(0, root.contentHeight - root.height);
            root.contentY = Math.max(0, Math.min(max, root.contentY - e.angleDelta.y * 0.9));
        }
    }
    Rectangle {
        parent: root
        visible: root.contentHeight > root.height + 1
        anchors.right: parent.right
        anchors.rightMargin: 3
        width: 3
        radius: 2
        color: Theme.ink3
        opacity: root.moving || near.hovered ? 0.7 : 0.22
        height: Math.max(28, root.height * root.height / Math.max(1, root.contentHeight))
        y: (root.height - height) * root.contentY / Math.max(1, root.contentHeight - root.height)
        Behavior on opacity { NumberAnimation { duration: Motion.d(300) } }
    }
    HoverHandler { id: near }
}
