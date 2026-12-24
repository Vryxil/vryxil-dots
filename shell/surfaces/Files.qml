// Abrir y guardar: el selector de archivos de todas las aplicaciones. Un archivador de fuelle que se abre por el
// medio; a un lado sus pestañas, en el centro la carpeta y al otro lo elegido, de cerca. Se ajusta a cualquier pantalla.
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.design
import qs.surfaces.files

Overlay {
    id: overlay
    name: "files"
    openMs: 1050
    closeMs: 460
    sticky: true
    onOutside: Chooser.tuck()
    onAliveChanged: if (!alive) Chooser.forget()

    FocusScope {
        id: root
        focus: true
        readonly property var ask: Chooser.ask
        readonly property bool saving: Chooser.mode === "save"
        readonly property var app: ask?.from ? DesktopEntries.byId(ask.from) ?? DesktopEntries.heuristicLookup(ask.from) : null
        readonly property bool low: stage.height < 560
        readonly property bool wide: stage.width >= 940
        property bool making: false     // escribiendo el nombre de una carpeta nueva
        // En el primer fotograma sale solo la penumbra, que es la respuesta; el contenido se prepara en el siguiente.
        property bool seated: Motion.none
        Connections { target: root.seated ? null : root.Window.window; function onFrameSwapped(): void { root.seated = true; } }
        Timer { running: !root.seated; interval: 120; onTriggered: root.seated = true }

        // ------------------------------------------------ ritmo
        readonly property bool priming: overlay.progress < 0.003
        function phase(from: real, to: real): real {
            if (!Motion.full) return 1;
            const p = overlay.progress;
            if (!overlay.open) {
                const gone = from > 0 ? 0.35 + Math.min(0.5, from) * 0.4 : 0, out = Math.max(0, (p - gone) / (1 - gone));
                return out * out * (3 - 2 * out);
            }
            return 1 - Math.pow(1 - Math.max(0, Math.min(1, (p - from) / (to - from))), 4);
        }
        // La hoja recibe el tiempo tal cual: sus pliegues ya frenan solos. Al cerrar espera a quedarse vacía.
        function sheet(open: real, close: real): real { return !Motion.full ? 1 : Math.min(1, overlay.progress / (overlay.open ? open : close)); }
        // Antes del gesto se dibuja todo una vez, sin que se vea: letras y sombreadores quedan listos.
        function shown(from: real, to: real): real { return priming ? 0.002 : phase(from, to); }

        // ------------------------------------------------ teclado
        Component.onCompleted: ready()
        function ready(): void {
            if (!saving) { search.focusInput(); return; }
            namer.focusInput();
            // Se cambia el nombre, no la extensión.
            const dot = Chooser.name.lastIndexOf(".");
            namer.input.select(0, dot > 0 ? dot : Chooser.name.length);
        }
        function leave(): void {
            if (making) { making = false; ready(); }
            else if (Chooser.confirm) { Chooser.confirm = ""; ready(); }
            else if (Chooser.query) Chooser.query = "";
            else if (Object.keys(Chooser.marks).length) Chooser.marks = {};
            else Chooser.cancel();
        }
        Keys.onEscapePressed: leave()
        Keys.onPressed: e => { e.accepted = shortcut(e); }
        function shortcut(e: var): bool {
            const ctrl = e.modifiers & Qt.ControlModifier, alt = e.modifiers & Qt.AltModifier;
            if (alt && e.key === Qt.Key_Left) Chooser.step(-1);
            else if (alt && e.key === Qt.Key_Right) Chooser.step(1);
            else if (alt && e.key === Qt.Key_Up) Chooser.up();
            else if (ctrl && e.key === Qt.Key_H) Chooser.reveal(!Chooser.hidden);
            else if (ctrl && e.key === Qt.Key_L) { search.focusInput(); Chooser.query = (Chooser.folder.path.startsWith("/") ? Chooser.folder.path : "") + (Chooser.folder.path === "/" ? "" : "/"); }
            else if (ctrl && e.key === Qt.Key_F) search.focusInput();
            else if (ctrl && e.key === Qt.Key_N) make();
            else if (ctrl && e.key === Qt.Key_1) Chooser.lay(false);
            else if (ctrl && e.key === Qt.Key_2) Chooser.lay(true);
            else if (ctrl && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) Chooser.accept(false);
            else return false;
            return true;
        }
        function make(): void { if (Chooser.folder.fixed) return; making = true; fresh.text = ""; fresh.focusInput(); }
        // El buscador lleva también la lista: se escribe para encontrar y se anda con las flechas.
        function walk(e: var): bool {
            const extend = !!(e.modifiers & Qt.ShiftModifier), empty = Chooser.query === "";
            if (e.modifiers & (Qt.AltModifier | Qt.ControlModifier)) {
                if (e.key === Qt.Key_A && (e.modifiers & Qt.ControlModifier) && Chooser.multiple && !Chooser.typing) { Chooser.span(0, Chooser.entries.length - 1); return true; }
                return shortcut(e);
            }
            switch (e.key) {
            case Qt.Key_Down: pane.step(pane.columns, extend); return true;
            case Qt.Key_Up: pane.step(-pane.columns, extend); return true;
            case Qt.Key_PageDown: pane.step(pane.page, extend); return true;
            case Qt.Key_PageUp: pane.step(-pane.page, extend); return true;
            case Qt.Key_Home: if (!empty) return false; pane.step(-1e6, extend); return true;
            case Qt.Key_End: if (!empty) return false; pane.step(1e6, extend); return true;
            case Qt.Key_Right:
                if (!empty) return false;
                if (Chooser.tiles) pane.step(1, extend); else if (Chooser.picked?.s < 0) Chooser.open(Chooser.picked);
                return true;
            case Qt.Key_Left: if (!empty) return false; Chooser.tiles ? pane.step(-1, extend) : Chooser.up(); return true;
            case Qt.Key_Backspace: if (!empty) return false; Chooser.up(); return true;
            case Qt.Key_Space:
                if (!empty) return false;
                if (Chooser.multiple && Chooser.picked && (Chooser.dirs || Chooser.picked.s >= 0)) Chooser.mark(Chooser.picked);
                return true;
            case Qt.Key_Tab: if (!Chooser.fill) return false; Chooser.query = Chooser.fill; return true;
            case Qt.Key_Return: case Qt.Key_Enter:
                if (Chooser.typing || Object.keys(Chooser.marks).length || !Chooser.picked) Chooser.accept(false);
                else Chooser.open(Chooser.picked);
                return true;
            }
            return false;
        }
        Connections {
            target: Chooser
            function onNudged(): void { if (Motion.full) shake.restart(); }
            function onConfirmChanged(): void { if (Chooser.confirm) sure.forceActiveFocus(); }
            function onArrived(again: bool, way: int): void { if (!again && root.making) { root.making = false; root.ready(); } }
        }

        Item {
            id: stage
            readonly property real edge: root.width < 1100 || root.height < 700 ? 18 : 40
            width: Math.min(1120, root.width - 2 * edge)
            height: Math.min(720, root.height - 2 * edge)
            anchors.centerIn: parent
            opacity: !root.seated ? 0 : Motion.full ? 1 : overlay.progress
            SequentialAnimation {
                id: shake
                Move { target: stage; property: "anchors.horizontalCenterOffset"; to: 10; ms: 70 }
                Move { target: stage; property: "anchors.horizontalCenterOffset"; to: -7; ms: 90 }
                Move { target: stage; property: "anchors.horizontalCenterOffset"; to: 0; ms: 300; curve: Motion.swing }
            }

            // El fuelle se abre desde el medio hacia los dos lados.
            Pleat {
                anchors.fill: parent
                progress: root.sheet(0.46, 0.7)
                vertical: false
                hinge: 0.5
                folds: 6
                stagger: 1.1
                bleed: 56
                Sheet { anchors.fill: parent; elevation: 1; radii: Qt.vector4d(18, 18, 72, 18) }
                MouseArea { anchors.fill: parent }
            }

            ColumnLayout {
                anchors { fill: parent; margins: 20; topMargin: 16 }
                spacing: 0

                // ------------------------------------ cabecera
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    opacity: root.shown(0.28, 0.66)
                    transform: Translate { y: -18 * (1 - root.phase(0.28, 0.66)) }
                    IconImage { visible: root.app !== null; implicitSize: 30; source: root.app ? Icons.path(root.app.icon) : ""; Layout.rightMargin: 4 }
                    Mark { visible: root.app === null; size: 28; Layout.rightMargin: 4; open: root.phase(0.3, 0.92) }
                    Column {
                        Layout.fillWidth: true
                        T { width: parent.width; role: "title"; size: 24; text: root.ask?.title ?? "" }
                        T { width: parent.width; role: "caption"; visible: text !== ""; text: root.app?.name ?? "" }
                    }
                    Field {
                        id: search
                        Layout.preferredWidth: Math.min(270, stage.width * 0.27)
                        icon: "search"
                        placeholder: "Buscar o escribir una ruta"
                        text: Chooser.query
                        onTextChanged: Chooser.query = text
                        input.onActiveFocusChanged: if (input.activeFocus) Chooser.oops = ""
                        input.Keys.onPressed: e => { e.accepted = root.walk(e); }
                        Connections { target: Chooser; function onQueryChanged(): void { if (search.text !== Chooser.query) search.text = Chooser.query; } }
                        // Lo que falta de la ruta, en gris: ⇥ lo completa.
                        T {
                            visible: Chooser.fill !== "" && search.input.activeFocus
                            x: 38 + ruler.advanceWidth + 1
                            anchors.verticalCenter: parent.verticalCenter
                            width: search.width - x - 12
                            text: Chooser.fill.slice(search.text.length)
                            color: Theme.ink3
                            TextMetrics { id: ruler; font: search.input.font; text: search.text }
                        }
                    }
                    Button { kind: "quiet"; icon: Chooser.tiles ? "rows" : "tiles"; focusable: false; onClicked: { Chooser.lay(!Chooser.tiles); search.focusInput(); } }
                    Button { kind: "quiet"; icon: "eye"; current: Chooser.hidden; focusable: false; onClicked: Chooser.reveal(!Chooser.hidden) }
                    Button { kind: "quiet"; icon: "folder-new"; enabled: !Chooser.folder.fixed; focusable: false; onClicked: root.make() }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: 12
                    spacing: 0
                    Places {
                        Layout.fillHeight: true
                        Layout.preferredWidth: slim ? 64 : 186
                        slim: stage.width < 760
                        phase: root.shown
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.leftMargin: 14
                        spacing: 0
                        // -------------------------- camino
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            opacity: root.shown(0.32, 0.68)
                            Button { implicitHeight: 32; kind: "quiet"; icon: "left"; enabled: Chooser.back.length > 0; focusable: false; onClicked: Chooser.step(-1) }
                            Button { implicitHeight: 32; kind: "quiet"; icon: "right"; enabled: Chooser.forward.length > 0; focusable: false; onClicked: Chooser.step(1) }
                            Crumbs { Layout.fillWidth: true; Layout.leftMargin: 4 }
                        }
                        // -------------------------- carpeta nueva
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 50 * slip.reach
                            property real openness: root.making ? 1 : 0
                            Crease on openness { ms: 360 }
                            visible: openness > 0.001
                            Pleat {
                                id: slip
                                width: parent.width; height: 50
                                progress: parent.openness
                                folds: 2
                                RowLayout {
                                    anchors { fill: parent; topMargin: 5; bottomMargin: 5; rightMargin: 14 }
                                    spacing: 8
                                    Field { id: fresh; Layout.fillWidth: true; icon: "folder-new"; placeholder: "Nombre de la carpeta nueva"; onAccepted: if (root.making) Chooser.say({ mkdir: text }) }
                                    Button { text: "Crear"; enabled: fresh.text.trim() !== ""; onClicked: Chooser.say({ mkdir: fresh.text }) }
                                }
                            }
                        }
                        // -------------------------- orden
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 28
                            opacity: root.shown(0.34, 0.70)
                            component Order: Item {
                                id: by
                                property string what
                                property string label
                                readonly property bool on: Chooser.sort === what && Chooser.folder.path !== "recent:"
                                width: word.width + 18; height: 28
                                T { id: word; anchors.verticalCenter: parent.verticalCenter; role: "caption"; weight: by.on ? 620 : 430; text: by.label; color: by.on || press.hovered ? Theme.ink : Theme.ink3 }
                                Glyph { visible: by.on; x: word.width + 5; anchors.verticalCenter: parent.verticalCenter; name: "up"; size: 10; stroke: 2; color: Theme.accent; rotation: Chooser.down ? 180 : 0; Behavior on rotation { Move { ms: 380; curve: Motion.swing } } }
                                Tap { id: press; onClicked: Chooser.order(by.what) }
                            }
                            Order { x: 14; what: "name"; label: "Nombre" }
                            Order { visible: parent.width >= 380; x: parent.width - 124 - width + 18; what: "size"; label: "Tamaño" }
                            Order { visible: parent.width >= 380; x: parent.width - 26 - width + 18; what: "time"; label: "Fecha" }
                            Rectangle { anchors.bottom: parent.bottom; width: parent.width - 14; height: 1; color: Theme.line }
                        }
                        Pane {
                            id: pane
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.topMargin: 4
                            arrive: root.priming ? 1 : root.phase(0.32, 0.84)
                            opacity: root.shown(0.32, 0.5)
                            still: overlay.progress < 1
                            onOpened: row => Chooser.open(row)
                            onTouched: if (!root.saving || !namer.input.activeFocus) search.focusInput()
                        }
                    }
                    Preview {
                        visible: root.wide
                        Layout.fillHeight: true
                        Layout.bottomMargin: 6
                        Layout.preferredWidth: 232
                        arrive: root.priming ? 1 : root.phase(0.42, 0.92)
                        opacity: root.shown(0.42, 0.56)
                    }
                }

                // ------------------------------------ ya existe
                Item {
                    id: exists
                    Layout.fillWidth: true
                    Layout.preferredHeight: 62 * warning.reach
                    property real openness: Chooser.confirm !== "" ? 1 : 0
                    property string about       // se queda mientras se pliega
                    Connections { target: Chooser; function onConfirmChanged(): void { if (Chooser.confirm) exists.about = Chooser.confirm; } }
                    Crease on openness { ms: 440 }
                    visible: openness > 0.001
                    Pleat {
                        id: warning
                        y: 8; width: parent.width; height: 54
                        progress: parent.openness
                        folds: 2
                        Sheet { anchors.fill: parent; radius: 11; petal: 26; color: Theme.bloom; border: Theme.accent; borderOpacity: 0.5 }
                        RowLayout {
                            anchors { fill: parent; leftMargin: 18; rightMargin: 12 }
                            spacing: 10
                            T {
                                Layout.fillWidth: true
                                color: Theme.bloomInk; elide: Text.ElideMiddle
                                text: `Ya hay un «${exists.about}» aquí. Si lo reemplazas, el de antes se pierde.`
                            }
                            Button { text: "Cambiar el nombre"; onClicked: { Chooser.confirm = ""; root.ready(); } }
                            Button { id: sure; kind: "solid"; text: "Reemplazar"; onClicked: Chooser.accept(true) }
                        }
                    }
                }

                // ------------------------------------ lo que pide la aplicación
                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: 10
                    visible: (root.ask?.choices.length ?? 0) > 0
                    spacing: 18
                    opacity: root.shown(0.38, 0.74)
                    Repeater {
                        model: root.ask?.choices ?? []
                        Row {
                            id: choice
                            required property var modelData
                            readonly property string now: Chooser.choices[modelData.id] ?? modelData.value
                            function set(v: string): void { const next = Object.assign({}, Chooser.choices); next[modelData.id] = v; Chooser.choices = next; }
                            spacing: 10
                            T { anchors.verticalCenter: parent.verticalCenter; role: "label"; color: Theme.ink2; text: choice.modelData.label }
                            Toggle { visible: !choice.modelData.options.length; anchors.verticalCenter: parent.verticalCenter; checked: choice.now === "true"; onToggled: on => choice.set(on ? "true" : "false") }
                            Picker { visible: choice.modelData.options.length > 0; width: 190; options: choice.modelData.options; value: choice.now; onPicked: v => choice.set(v) }
                        }
                    }
                }

                // ------------------------------------ pie
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    spacing: 10
                    opacity: root.shown(0.40, 0.78)
                    transform: Translate { y: 20 * (1 - root.phase(0.40, 0.84)) }
                    Field {
                        id: namer
                        visible: root.saving
                        Layout.fillWidth: true
                        icon: "edit"
                        placeholder: "Nombre del archivo"
                        text: Chooser.name
                        onTextChanged: Chooser.name = text
                        onAccepted: Chooser.accept(false)
                        input.Keys.onDownPressed: { search.focusInput(); pane.step(1, false); }
                        input.Keys.onUpPressed: { search.focusInput(); pane.step(-1, false); }
                        Connections { target: Chooser; function onNameChanged(): void { if (namer.text !== Chooser.name) namer.text = Chooser.name; } }
                    }
                    T {
                        Layout.fillWidth: true
                        visible: !root.saving
                        role: "serif"; size: 17
                        elide: Text.ElideMiddle
                        font.italic: !Chooser.chosen.length && !Chooser.typing
                        readonly property var rows: Object.values(Chooser.marks)
                        readonly property var one: rows[0] ?? Chooser.picked
                        color: Chooser.oops ? Theme.bad : one || Chooser.typing ? Theme.ink : Theme.ink3
                        text: Chooser.oops || (Chooser.typing ? Chooser.query : rows.length > 1 ? `${rows.length} elegidos, ${Chooser.bytes(rows.reduce((sum, r) => sum + Math.max(0, r.s), 0))}`
                            : one ? one.n : Chooser.dirs ? "Aquí mismo, en " + (Chooser.folder.crumbs[Chooser.folder.crumbs.length - 1]?.label ?? "") : Chooser.multiple ? "Elige uno o varios archivos" : "Elige un archivo")
                    }
                    Picker {
                        visible: (root.ask?.filters.length ?? 0) > 0 && !Chooser.dirs
                        implicitWidth: Math.min(220, stage.width * 0.22)
                        options: (root.ask?.filters ?? []).map((label, i) => ({ value: i, label: label }))
                        value: Chooser.filter
                        onPicked: v => { Chooser.sift(v); search.focusInput(); }
                    }
                    Button { text: "Cancelar"; onClicked: Chooser.cancel() }
                    Button {
                        kind: "solid"
                        text: root.ask?.accept ?? ""
                        enabled: root.saving ? Chooser.name.trim() !== "" : Chooser.dirs || Chooser.typing || Chooser.chosen.length > 0
                        onClicked: Chooser.accept(false)
                    }
                }
                T { visible: root.saving && Chooser.oops !== ""; Layout.topMargin: 6; Layout.leftMargin: 4; role: "caption"; size: 13; color: Theme.bad; text: Chooser.oops }
                Row {
                    visible: !root.low
                    Layout.topMargin: 14
                    Layout.leftMargin: 2
                    spacing: 20
                    opacity: root.shown(0.46, 0.84)
                    Kbd { keys: Chooser.tiles ? "← ↑ ↓ →" : "↑ ↓"; does: "Moverse" }
                    Kbd { keys: "↵"; does: root.saving ? "Guardar" : "Abrir" }
                    Kbd { visible: Chooser.dirs; keys: "Ctrl ↵"; does: "Elegir la carpeta" }
                    Kbd { visible: Chooser.multiple; keys: "Espacio"; does: "Marcar" }
                    Kbd { keys: "Retroceso"; does: "Subir" }
                    Kbd { keys: "Ctrl H"; does: "Ocultos" }
                    Kbd { keys: "Esc"; does: "Cancelar" }
                }
            }
        }
    }
}
