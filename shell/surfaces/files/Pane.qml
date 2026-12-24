// Lo que hay en la carpeta, en lista o en láminas. Al cambiar de carpeta, la que se deja se pliega contra un lado
// mientras la nueva se despliega desde el otro: hacia dentro llega por la derecha; hacia fuera, por la izquierda.
import QtQuick
import qs.core
import qs.design

Item {
    id: root
    property real arrive: 1             // despliegue al abrir la pantalla
    property bool still: false          // todavía no se mueve nada
    signal opened(var row)
    signal touched()                    // se ha elegido con el ratón
    readonly property Flickable view: Chooser.tiles ? grid : list
    readonly property int page: Math.max(1, Math.floor(view.height / (Chooser.tiles ? grid.cellHeight : 40)) - 1) * columns
    readonly property int columns: Chooser.tiles ? grid.columns : 1
    property int anchor: 0              // desde dónde se extiende con ⇧
    readonly property bool several: Object.keys(Chooser.marks).length > 0   // con varias marcadas, el cursor solo se perfila

    function step(d: int, extend: bool): void {
        const n = Chooser.entries.length;
        if (!n) return;
        const from = Chooser.cursor;
        Chooser.cursor = from < 0 ? (d > 0 ? 0 : n - 1) : Math.max(0, Math.min(n - 1, from + d));
        if (extend && Chooser.multiple) Chooser.span(anchor, Chooser.cursor);
        else anchor = Chooser.cursor;
        show();
    }
    function show(): void { if (Chooser.cursor >= 0) view.positionViewAtIndex(Chooser.cursor, ListView.Contain); }
    function press(row: var, index: int, e: var): void {
        const file = Chooser.dirs || row.s >= 0;
        if (Chooser.multiple && file && (e.modifiers & Qt.ControlModifier)) {
            // Lo que ya estaba elegido sin marcar entra en la selección.
            if (!Object.keys(Chooser.marks).length && Chooser.picked && Chooser.cursor !== index && (Chooser.dirs || Chooser.picked.s >= 0)) Chooser.mark(Chooser.picked, true);
            Chooser.mark(row);
            anchor = index;
        } else if (Chooser.multiple && (e.modifiers & Qt.ShiftModifier)) {
            Chooser.span(Math.max(0, anchor), index);
        } else {
            Chooser.marks = {};
            anchor = index;
        }
        Chooser.cursor = index;
        if (Chooser.mode === "save" && row.s >= 0) Chooser.name = row.n;
        touched();
    }
    // Cambiar de vista conserva el sitio.
    onViewChanged: Qt.callLater(show)

    // El papel de la lista solo hace falta mientras se pliega: quieta, es la propia hoja.
    component Paper: Sheet { anchors.fill: parent; radius: 10; borderOpacity: 0.35 }

    // ------------------------------------------------ paso de carpeta
    property int way: 1
    property real turn: 1
    property var pending: null
    Component.onCompleted: Chooser.gate = leave
    Component.onDestruction: Chooser.gate = null
    function leave(put: var): void {
        finish();
        if (!Motion.full || still || !visible) { put(); return; }
        pending = put;
        ghost.sourceItem = live;        // guarda lo que se ve ahora
        late.start();
    }
    function swap(): void {
        const put = pending;
        pending = null;
        late.stop();
        if (!put) return;
        turn = 0;
        put();
        folding.restart();
    }
    function finish(): void {
        if (pending) { const put = pending; pending = null; late.stop(); put(); }
        folding.stop();
        turn = 1;
        ghost.sourceItem = null;
    }
    Timer { id: late; interval: 60; onTriggered: root.swap() }      // la pantalla puede no estar pidiendo fotogramas
    SequentialAnimation {
        id: folding
        Move { target: root; property: "turn"; from: 0; to: 1; ms: 560; curve: Motion.steady }
        ScriptAction { script: ghost.sourceItem = null }
    }
    Connections {
        target: Chooser
        function onArrived(again: bool, way: int): void {
            if (again) return;
            root.way = way;
            root.anchor = Math.max(0, Chooser.cursor);
            list.contentY = list.originY;
            grid.contentY = grid.originY;
            root.show();
        }
    }
    Pleat {
        anchors.fill: parent
        visible: ghost.sourceItem !== null
        // Lisa y a la vista hasta tener la copia: escondida no se copiaría nada, y se iría una hoja en blanco. Después, las dos
        // comparten el borde: lo que una gana lo pierde la otra.
        progress: root.pending ? 1 : fit(1 - coming.reach)
        vertical: false
        folds: 7
        stagger: 0.3
        hinge: root.way > 0 ? 0 : 1
        Paper { visible: root.turn < 1 }
        ShaderEffectSource {
            id: ghost
            anchors.fill: parent
            live: false
            sourceItem: null
            onScheduledUpdateCompleted: if (root.pending) Qt.callLater(root.swap)
        }
    }

    Pleat {
        id: coming
        anchors.fill: parent
        progress: Math.min(root.arrive, root.turn)
        vertical: root.arrive < 1
        folds: vertical ? 6 : 7
        stagger: vertical ? 0.7 : 0.3
        hinge: vertical || root.way < 0 ? 0 : 1

        Item {
            id: live
            anchors.fill: parent
            Paper { visible: root.turn < 1 || root.arrive < 1 }

            component Pick: MouseArea {
                required property var row
                required property int place
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                onClicked: e => root.press(row, place, e)
                onDoubleClicked: e => { if (!(e.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))) root.opened(row); }
            }
            // La señal de «también esta»: aparece al acercarse si se pueden elegir varias.
            component Tick: Loader {
                id: tick
                property var row
                property bool near: false
                property bool on: false
                active: Chooser.multiple && (Chooser.dirs || row.s >= 0) && (near || on || (item?.near ?? false))
                width: 20; height: 20
                sourceComponent: Item {
                    readonly property alias near: hand.hovered
                    Sheet { anchors.fill: parent; radius: 6; petal: tick.on ? 10 : 6; color: tick.on ? Theme.accent : Theme.paper; border: tick.on ? Theme.accent : Theme.ink3 }
                    Glyph { anchors.centerIn: parent; visible: tick.on; name: "check"; size: 13; stroke: 2.2; color: Theme.accentInk }
                    Tap { id: hand; anchors.margins: -5; onClicked: { Chooser.mark(tick.row); root.touched(); } }
                }
            }

            ListView {
                id: list
                anchors.fill: parent
                visible: !Chooser.tiles
                model: visible ? Chooser.entries : []
                clip: true
                reuseItems: true
                boundsBehavior: Flickable.StopAtBounds
                cacheBuffer: 240
                currentIndex: -1
                highlightFollowsCurrentItem: false
                Glide { view: list }
                delegate: Item {
                    id: line
                    required property var modelData
                    required property int index
                    readonly property bool on: index === Chooser.cursor
                    readonly property bool marked: !!Chooser.marks[Chooser.path(modelData)]
                    property real openness: marked || on && !root.several ? 1 : 0
                    Behavior on openness { enabled: !list.moving; Move { ms: 300 } }
                    width: list.width; height: 40
                    // Cada fila crea solo lo que enseña: al entrar en una carpeta se hacen todas de golpe.
                    Loader {
                        anchors { fill: parent; topMargin: 1; bottomMargin: 1; rightMargin: 14 }
                        active: line.openness > 0.01 || line.on || pick.containsMouse
                        sourceComponent: Sheet {
                            color: line.openness > 0.01 ? Theme.mix(Theme.raised, Theme.bloom, line.openness) : Theme.raised
                            border: line.on ? Theme.accent : Theme.line
                            borderOpacity: line.on ? 0.65 : 0.5
                            radius: 9; petal: 9 + 13 * line.openness
                        }
                    }
                    Pick { id: pick; row: line.modelData; place: line.index }
                    Glyph {
                        x: 14 + 3 * line.openness; anchors.verticalCenter: parent.verticalCenter
                        name: line.modelData.k; size: 18
                        color: line.openness > 0.5 || line.modelData.s < 0 ? Theme.accent : Theme.ink3
                    }
                    T {
                        id: label
                        readonly property real room: line.width - x - (line.width < 380 ? 30 : 212) - (tick.active ? 26 : 0)
                        x: 44 + 3 * line.openness
                        anchors.verticalCenter: parent.verticalCenter
                        width: place.active ? Math.min(implicitWidth, room * 0.62) : room
                        text: line.modelData.n
                        elide: Text.ElideMiddle
                        color: line.openness > 0.5 ? Theme.bloomInk : Theme.ink
                    }
                    Loader {
                        id: place
                        active: line.modelData.p !== undefined
                        x: label.x + label.width + 12
                        width: label.room - label.width - 12
                        anchors.verticalCenter: parent.verticalCenter
                        sourceComponent: T {
                            role: "caption"; elide: Text.ElideLeft
                            text: Chooser.where(line.modelData)
                            color: line.openness > 0.5 ? Theme.bloomInk : Theme.ink3
                        }
                    }
                    Tick { id: tick; row: line.modelData; on: line.marked; near: pick.containsMouse; anchors { right: parent.right; rightMargin: line.width < 380 ? 24 : 216; verticalCenter: parent.verticalCenter } }
                    T {
                        visible: line.width >= 380
                        x: line.width - 204; width: 80; anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        role: "caption"; text: line.modelData.s < 0 ? "" : Chooser.bytes(line.modelData.s)
                        color: line.openness > 0.5 ? Theme.bloomInk : Theme.ink3
                    }
                    T {
                        visible: line.width >= 380
                        x: line.width - 112; width: 86; anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        role: "caption"; text: Chooser.when(line.modelData.t)
                        color: line.openness > 0.5 ? Theme.bloomInk : Theme.ink3
                    }
                }
            }
            GridView {
                id: grid
                readonly property int columns: Math.max(2, Math.floor((width - 14) / 148))
                anchors.fill: parent
                visible: Chooser.tiles
                model: visible ? Chooser.entries : []
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                cellWidth: Math.floor((width - 14) / columns)
                cellHeight: Math.round((cellWidth - 14) * 0.66) + 44
                cacheBuffer: 200
                currentIndex: -1
                highlightFollowsCurrentItem: false
                Glide { view: grid }
                delegate: Item {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool on: index === Chooser.cursor
                    readonly property bool marked: !!Chooser.marks[Chooser.path(modelData)]
                    readonly property bool pictured: modelData.s >= 0 && (modelData.k === "image" || modelData.k === "film")
                    property string picture: ""
                    property real openness: marked || on && !root.several ? 1 : 0
                    Behavior on openness { Move { ms: 360; curve: Motion.swing } }
                    width: grid.cellWidth; height: grid.cellHeight
                    Component.onCompleted: if (pictured) { picture = Chooser.thumbs[Chooser.path(modelData)] ?? ""; if (!picture) Chooser.thumb(modelData); }
                    Connections {
                        target: tile.pictured && !tile.picture ? Chooser : null
                        function onThumbed(path: string, file: string): void { if (path === Chooser.path(tile.modelData)) tile.picture = file; }
                    }
                    Item {
                        id: frame
                        x: 5; y: 5
                        width: parent.width - 14; height: parent.height - 44
                        scale: 1 + 0.03 * tile.openness
                        // Una carpeta es un fuelle: sus hojas asoman, y más cuando se elige.
                        Repeater {
                            model: tile.modelData.s < 0 ? 2 : 0
                            Sheet {
                                required property int index
                                property real out: (2 - index) * (4 + 3 * tile.openness + (pick2.containsMouse ? 2 : 0))
                                Behavior on out { Move { ms: 320; curve: Motion.swing } }
                                x: 9 * (2 - index); width: parent.width - 2 * x
                                y: 14 - out; height: 40
                                radius: 7; petal: 7
                                color: Theme.mix(Theme.raised, Theme.bloom, 0.35 + 0.3 * index)
                                border: Theme.accent; borderOpacity: 0.25
                            }
                        }
                        Sheet {
                            anchors.fill: parent
                            anchors.margins: -4 * tile.openness
                            anchors.topMargin: tile.modelData.s < 0 ? 14 : -4 * tile.openness
                            radii: Qt.vector4d(10, 10, 14 + 16 * tile.openness, 10)
                            color: tile.openness > 0.01 ? Theme.mix(Theme.sunken, Theme.bloom, Math.min(1, tile.openness)) : pick2.containsMouse ? Theme.raised : Theme.sunken
                            border: tile.on ? Theme.accent : Theme.line
                            borderOpacity: tile.on ? 0.8 : 0.5
                        }
                        Glyph {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: tile.modelData.s < 0 ? 7 : 0
                            visible: !art.ready
                            name: tile.modelData.k; size: 38; stroke: 1.1
                            color: tile.openness > 0.5 || tile.modelData.s < 0 ? Theme.accent : Theme.ink3
                        }
                        Masked {
                            id: art
                            anchors.fill: parent
                            source: Chooser.address(tile.picture)
                            visible: tile.picture !== ""
                            decode: 256
                            radii: Qt.vector4d(9, 9, 12 + 14 * tile.openness, 9)
                        }
                    }
                    T {
                        x: 5; width: parent.width - 14; y: parent.height - 32
                        horizontalAlignment: Text.AlignHCenter
                        role: "label"
                        text: tile.modelData.n
                        elide: Text.ElideMiddle
                        color: tile.on ? Theme.ink : Theme.ink2
                    }
                    Pick { id: pick2; row: tile.modelData; place: tile.index }
                    Tick { row: tile.modelData; on: tile.marked; near: pick2.containsMouse; x: 12; y: 12 }
                }
            }
            Column {
                anchors.centerIn: parent
                width: parent.width * 0.8
                spacing: 8
                visible: Chooser.entries.length === 0 && Chooser.folder.path !== ""
                T {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "title"
                    text: Chooser.folder.error ? "No se puede abrir" : Chooser.typing ? "Ve a esa ruta con ↵" : Chooser.query ? "Nada con ese nombre" : Chooser.dirs ? "Sin carpetas dentro" : Chooser.folder.rest ? "Nada de lo que se pide" : "Carpeta vacía"
                }
                T {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; role: "caption"; size: 13
                    text: Chooser.folder.error || (Chooser.query || !Chooser.folder.rest ? "" : Chooser.dirs ? (Chooser.folder.rest === 1 ? "Hay 1 archivo." : `Hay ${Chooser.folder.rest} archivos.`)
                        : Chooser.folder.rest === 1 ? "Hay 1 archivo de otro tipo." : `Hay ${Chooser.folder.rest} archivos de otros tipos.`)
                }
            }
            // La barra de desplazamiento, la misma para las dos vistas.
            Rectangle {
                readonly property real length: root.view.contentHeight
                visible: length > root.view.height + 1
                anchors.right: parent.right; anchors.rightMargin: 3
                width: grip.containsMouse || grip.pressed ? 7 : 3
                height: Math.max(36, parent.height * parent.height / Math.max(1, length))
                y: (parent.height - height) * (root.view.contentY - root.view.originY) / Math.max(1, length - parent.height)
                radius: 3.5
                color: grip.pressed ? Theme.accent : Theme.ink3
                opacity: grip.containsMouse || grip.pressed ? 0.95 : 0.55
                Behavior on width { Move { ms: 260; curve: Motion.swing } }
                MouseArea {
                    id: grip
                    property real hold: 0
                    anchors { fill: parent; leftMargin: -7; rightMargin: -4 }
                    hoverEnabled: true
                    preventStealing: true
                    onPressed: e => hold = e.y
                    onPositionChanged: e => {
                        if (!pressed) return;
                        const run = live.height - parent.height, y = Math.max(0, Math.min(run, parent.y + e.y - hold));
                        root.view.contentY = root.view.originY + y / Math.max(1, run) * (root.view.contentHeight - root.view.height);
                    }
                }
            }
        }
    }
}
