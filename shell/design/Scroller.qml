// Desplazamiento vertical. La barra es fina en reposo; al acercarse engorda y se puede arrastrar.
import QtQuick
import qs.core

Flickable {
    id: root
    contentWidth: width
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    function reveal(item: Item): void {
        const y = item.mapToItem(contentItem, 0, 0).y;
        if (y < contentY + 20) glide.go(y - 40, 380);
        else if (y + item.height > contentY + height - 20) glide.go(y + item.height - height + 40, 380);
    }
    onDragStarted: glide.halt()
    onContentYChanged: awake.restart()
    Timer { id: awake; interval: 700 }
    Glide { id: glide; view: root }
    HoverHandler { id: near }

    Item {
        id: rail
        parent: root
        z: 2
        visible: root.contentHeight > root.height + 1
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
        width: 14
        readonly property bool hot: grip.containsMouse || grip.pressed
        Rectangle {
            id: thumb
            anchors.right: parent.right
            anchors.rightMargin: rail.hot ? 2 : 3
            width: rail.hot ? 7 : 3
            height: Math.max(36, rail.height * rail.height / Math.max(1, root.contentHeight))
            y: (rail.height - height) * (root.contentY - glide.top) / Math.max(1, glide.bottom - glide.top)
            radius: 3.5
            bottomRightRadius: rail.hot ? 1 : 3.5
            color: grip.pressed ? Theme.accent : Theme.ink3
            opacity: rail.hot ? 0.95 : awake.running || near.hovered ? 0.7 : 0.3
            Behavior on width { Move { ms: 260; curve: Motion.swing } }
            Behavior on color { Tint {} }
            Behavior on opacity { NumberAnimation { duration: Motion.d(300) } }
        }
        MouseArea {
            id: grip
            property real hold: 0       // punto del tirador por el que se ha cogido
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            function place(y: real): real { return glide.top + (y - hold) / Math.max(1, rail.height - thumb.height) * (glide.bottom - glide.top); }
            onPressed: e => {
                glide.halt();
                const inside = e.y > thumb.y - 6 && e.y < thumb.y + thumb.height + 6;
                hold = inside ? e.y - thumb.y : thumb.height / 2;
                if (!inside)
                    glide.go(place(e.y), 260);
            }
            onPositionChanged: e => {
                if (!pressed) return;
                glide.halt();
                root.contentY = glide.limit(place(e.y));
            }
        }
    }
}
