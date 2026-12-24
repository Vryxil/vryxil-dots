// Pantalla de entrada. Una puerta de papel en medio de tu fondo: la misma arcada, la misma letra y los
// mismos colores que encontrarás dentro.
import QtQuick
import QtCore
import "core"
import "design"

Item {
    id: root
    width: 1920
    height: 1080

    // Todo se dibuja a 1080 líneas y se escala: se ve igual en un portátil pequeño y en 4K.
    readonly property real unit: Math.max(0.5, Math.min(width / 1240, height / 1000))
    readonly property bool main: typeof primaryScreen === "undefined" || primaryScreen

    // -------------------------------------------------------------- personas y sesiones
    property var people: []
    property int at: 0
    readonly property var person: people[at] ?? null
    property string typed: ""                    // nombre escrito a mano cuando SDDM no da la lista
    readonly property string who: person ? person.name : typed

    component Person: Item {
        id: one
        required property int index
        required property string name
        required property string realName
        required property string icon
        readonly property string folder: "file://" + (config.data || "/var/lib/plisse/greeter") + "/" + encodeURIComponent(name) + "/"
        readonly property string label: realName || name
        property var look: ({ colors: "" })
        // Solo datos: un archivo de valores, no código.
        Settings { id: file; location: one.folder + "theme.conf" }
        function read(): void {
            const get = (key, fallback) => String(file.value(key, fallback));
            look = {
                colors: get("colors", ""), mode: get("mode", "dark"), motion: get("motion", "full"),
                grain: get("grain", "true") === "true", clock24: get("clock24", "true") === "true", cover: get("fit", "cover") === "cover",
                pictured: get("wallpaper", "") !== "", portrayed: get("portrait", "") !== ""
            };
        }
        readonly property url face: look.portrayed ? folder + "portrait.jpg" : /\/faces\/\.face\.icon$/.test(icon) ? "" : icon
    }
    Repeater {
        model: userModel
        delegate: Person { visible: false }
        onItemAdded: (i, item) => { root.people = [...root.people, item]; }
    }
    // Las listas de SDDM se llenan al terminar de cargar; se empieza justo después.
    Component.onCompleted: Qt.callLater(begin)
    property bool ready: false
    function begin(): void {
        people.forEach(p => p.read());
        const last = people.findIndex(p => p.name === userModel.lastUser);
        at = Math.max(0, last);
        dress();
        ready = true;
        open = 1;
        // Si nadie ha entrado nunca, la sesión propuesta es Hyprland.
        session = userModel.lastUser ? Math.max(0, sessionModel.lastIndex) : Math.max(0, sessions.findIndex(s => /(^|\/)hyprland\.desktop$/.test(s.file)));
        (person ? secret : name).input.forceActiveFocus();
    }
    onPersonChanged: if (ready) { dress(); secret.text = ""; note = ""; }

    property var sessions: []
    property int session: 0
    Repeater {
        model: sessionModel
        delegate: Item {
            required property string name
            required property string file
            visible: false
        }
        onItemAdded: (i, item) => { root.sessions = [...root.sessions, item]; }
    }

    // -------------------------------------------------------------- vestuario
    // Cada persona trae su fondo y su paleta. Quien no tenga, usa los de la primera que los tenga.
    readonly property var dressed: person?.look.colors ? person : people.find(p => p.look.colors) ?? null
    property string backdrop
    function dress(): void {
        const from = person?.look.colors ? person : people.find(p => p.look.colors) ?? null;
        if (from) {
            Theme.wear(from.look);
            Motion.level = from.look.motion;
        } else {
            Motion.level = "full";
        }
        backdrop = from && from.look.pictured ? from.folder + "wallpaper.jpg" : Qt.resolvedUrl(config.background || "wallpaper.jpg");
    }

    // -------------------------------------------------------------- entrar
    property bool busy: false
    property string note: ""
    property bool wrong: false
    property real open: 0                       // 0 plegado, 1 en su sitio
    Behavior on open { NumberAnimation { duration: Motion.d(1500) } }
    property real ajar: 0                       // la hoja, al entrar
    Behavior on ajar { Move { ms: 700; curve: Motion.glide } }
    function phase(from: real, to: real): real {
        const t = Math.max(0, Math.min(1, (open - from) / (to - from)));
        return 1 - Math.pow(1 - t, 4);
    }
    function enter(): void {
        if (busy || !who)
            return;
        busy = true;
        note = "";
        sddm.login(who, secret.text, session);
    }
    function pass(d: int): void {
        if (people.length > 1 && !busy)
            at = (at + d + people.length) % people.length;
    }
    Connections {
        target: sddm
        function onLoginSucceeded(): void { root.ajar = 1; }
        function onLoginFailed(): void {
            root.busy = false;
            root.wrong = true;
            root.note = "No coincide. Prueba otra vez";
            secret.text = "";
            secret.input.forceActiveFocus();
        }
        function onInformationMessage(message: string): void { root.wrong = false; root.note = message; }
    }
    // Las teclas de paso funcionan también mientras se escribe la contraseña.
    Shortcut { sequences: ["Alt+Left", "Ctrl+Left"]; onActivated: root.pass(-1) }
    Shortcut { sequences: ["Alt+Right", "Ctrl+Right"]; onActivated: root.pass(1) }
    Shortcut { sequence: "F2"; onActivated: { root.session = (root.session + 1) % Math.max(1, root.sessions.length); tags.flash(); } }

    // -------------------------------------------------------------- fondo
    Rectangle { anchors.fill: parent; color: Theme.stage }
    Image {
        id: under
        anchors.fill: parent
        fillMode: over.fillMode
        sourceSize.width: over.sourceSize.width
    }
    Pleat {
        id: curtain
        anchors.fill: parent
        vertical: false
        folds: 6
        progress: 1
        Image {
            id: over
            anchors.fill: parent
            source: root.backdrop
            asynchronous: true
            fillMode: (root.dressed?.look.cover ?? true) ? Image.PreserveAspectCrop : Image.PreserveAspectFit
            sourceSize.width: Math.min(2560, root.width * 1.2)
            property bool first: true
            onSourceChanged: if (!first) curtain.progress = 0
            onStatusChanged: {
                if (status === Image.Error && String(source) !== String(Qt.resolvedUrl("wallpaper.jpg")))
                    root.backdrop = Qt.resolvedUrl("wallpaper.jpg");
                if (status !== Image.Ready)
                    return;
                if (first) { first = false; under.source = source; return; }
                fall.restart();
            }
        }
    }
    SequentialAnimation {
        id: fall
        Move { target: curtain; property: "progress"; from: 0; to: 1; ms: 1100; curve: Motion.steady }
        ScriptAction { script: under.source = over.source }
    }

    Item {
        id: stage
        visible: root.main
        width: root.width / root.unit
        height: root.height / root.unit
        scale: root.unit
        transformOrigin: Item.TopLeft

        // ---------------------------------------------------------- arcada
        // Tres arcos apoyados en el suelo; suben uno detrás de otro y el último es la puerta.
        Repeater {
            model: 2
            Sheet {
                required property int index
                readonly property real rise: root.phase(index * 0.1, 0.62 + index * 0.1)
                readonly property real grow: 1 + root.ajar * (0.9 - index * 0.25)
                width: (612 - index * 84) * grow
                height: (786 - index * 42) * grow
                x: (stage.width - width) / 2
                y: stage.height - height * rise
                radii: Qt.vector4d(width / 2, width / 2, 0, 0)
                color: Theme.mix(Theme.bloom, Theme.accent, index ? 0.12 : 0.5)
                border: Theme.accent
                borderOpacity: 0.25
                elevation: index ? 0.3 : 0.8
            }
        }
        // El umbral: la luz que se ve al abrir.
        Sheet {
            anchors.fill: door
            visible: root.ajar > 0 || door.push > 0
            radii: door.arch
            color: Theme.accent
            borderOpacity: 0
        }
        Item {
            id: door
            width: 444
            height: 702
            readonly property real rise: root.phase(0.22, 0.86)
            readonly property vector4d arch: Qt.vector4d(222, 222, 0, 0)
            x: (stage.width - width) / 2
            y: stage.height - height * rise
            // SDDM cierra esta pantalla en cuanto acepta la contraseña, así que la puerta se entreabre ya al
            // comprobarla. Si no coincide, vuelve a su marco con un golpe.
            property real push: root.busy ? 15 : 0
            Behavior on push { Move { ms: root.busy ? 520 : 760; curve: root.busy ? Motion.unfold : Motion.swing } }
            transform: Rotation {
                origin.x: 0
                origin.y: door.height / 2
                axis { x: 0; y: 1; z: 0 }
                angle: Motion.full ? door.push + (84 - door.push) * root.ajar : 0
            }
            Plain { radius: 222; bottomLeftRadius: 0; bottomRightRadius: 0; color: Theme.paper }
            Sheet { anchors.fill: parent; radii: door.arch; elevation: 0.5 }
            Item {
                id: inside
                anchors.fill: parent
                opacity: root.phase(0.5, 1) * (1 - root.ajar)

                T {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 70
                    role: "display"; size: 104
                    text: Qt.formatTime(clock.now, Theme.clock24 ? "HH:mm" : "h:mm")
                }
                T {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 190
                    role: "serif"; size: 21; font.italic: true; color: Theme.ink2
                    text: Qt.locale("es_ES").toString(clock.now, "dddd, d 'de' MMMM")
                }

                // Retrato, o la inicial si no hay.
                Item {
                    id: portrait
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 262
                    width: 92; height: 108
                    readonly property vector4d arch: Qt.vector4d(46, 46, 7, 7)
                    Sheet { anchors.fill: parent; radii: portrait.arch; color: Theme.bloom; borderOpacity: 0.3; visible: !face.ready }
                    T { visible: !face.ready; anchors.centerIn: parent; anchors.verticalCenterOffset: 5; role: "display"; size: 52; weight: 300; color: Theme.bloomInk; text: (root.person?.label ?? root.typed).charAt(0).toUpperCase() }
                    Masked { id: face; anchors.fill: parent; decode: 320; source: root.person?.face ?? ""; radii: portrait.arch }
                }
                Flip {
                    visible: root.person !== null
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 384
                    role: "serif"; size: 28; weight: 340
                    maxWidth: 340
                    text: root.person?.label ?? ""
                }
                Entry {
                    id: name
                    visible: root.person === null
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 378
                    placeholder: "Usuario"
                    text: root.typed
                    onTextChanged: root.typed = text
                    onAccepted: secret.input.forceActiveFocus()
                }
                Entry {
                    id: secret
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 440
                    placeholder: "Contraseña"
                    hidden: true
                    enabled: !root.busy
                    onTextChanged: if (text) root.note = ""
                    onAccepted: root.enter()
                    // La puerta pequeña: mismo gesto que la grande.
                    Item {
                        id: knob
                        anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                        width: 38; height: 40
                        activeFocusOnTab: true
                        Keys.onReturnPressed: root.enter()
                        Keys.onSpacePressed: root.enter()
                        readonly property bool lit: secret.text !== "" || go.hovered || activeFocus
                        property real glow: lit ? 1 : 0      // se anima el estado, no el color: así sigue a la paleta sin retraso
                        Behavior on glow { Move { ms: 260 } }
                        Sheet {
                            anchors.fill: parent
                            radii: Qt.vector4d(9, 9, 9 + 10 * knob.glow, 9)
                            color: Theme.mix(Theme.raised, Theme.accent, knob.glow)
                            border: Theme.accent
                            borderOpacity: knob.activeFocus ? 1 : 0.3
                        }
                        Glyph { anchors.centerIn: parent; name: "right"; size: 18; color: Theme.mix(Theme.ink3, Theme.accentInk, knob.glow) }
                        Tap { id: go; onClicked: root.enter() }
                    }
                }
                T {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 506
                    width: Math.min(implicitWidth, 340)
                    role: "body"; size: 14
                    readonly property bool caps: typeof keyboard !== "undefined" && keyboard.capsLock
                    color: root.wrong && root.note ? Theme.bad : caps && !root.busy ? Theme.warn : Theme.ink3
                    text: root.busy ? "Abriendo…" : caps ? (root.wrong && root.note ? "No coincide, y Bloq Mayús está activado" : "Bloq Mayús está activado") : root.note
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 636
                    spacing: 18
                    Kbd { keys: "↵"; does: "Entrar" }
                    Kbd { visible: root.people.length > 1; keys: "Alt ← →"; does: "Persona" }
                    Kbd { visible: root.sessions.length > 1; keys: "F2"; does: "Sesión" }
                }
            }
        }

        // ---------------------------------------------------------- vecinas
        // Las demás personas, en puertas pequeñas a los lados.
        Repeater {
            model: root.people.length > 1 ? root.people : []
            Item {
                id: other
                required property var modelData
                required property int index
                readonly property int off: index - root.at
                readonly property bool shown: off !== 0 && Math.abs(off) <= 3
                width: 128; height: 190
                x: stage.width / 2 + (off < 0 ? -(612 / 2 + 24 + width) + (off + 1) * (width + 14) : 612 / 2 + 24 + (off - 1) * (width + 14))
                y: stage.height - height * (shown ? root.phase(0.4, 1) : 0) * (1 - root.ajar)
                visible: y < stage.height - 1
                Behavior on x { Move { ms: 620 } }
                property real glow: near.hovered ? 1 : 0
                Behavior on glow { Move { ms: 260 } }
                Plain { radius: 64; bottomLeftRadius: 0; bottomRightRadius: 0; color: Theme.paper }
                Sheet { anchors.fill: parent; anchors.topMargin: -10 * other.glow; radii: Qt.vector4d(64, 64, 0, 0); color: Theme.mix(Theme.paper, Theme.raised, other.glow); border: Theme.mix(Theme.line, Theme.accent, other.glow); elevation: 0.4 + 0.2 * other.glow }
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 30; width: 58; height: 68
                    Sheet { anchors.fill: parent; visible: !small.ready; radii: Qt.vector4d(29, 29, 5, 5); color: Theme.bloom; borderOpacity: 0.3 }
                    T { visible: !small.ready; anchors.centerIn: parent; anchors.verticalCenterOffset: 3; role: "serif"; size: 28; color: Theme.bloomInk; text: other.modelData.label.charAt(0).toUpperCase() }
                    Masked { id: small; anchors.fill: parent; decode: 160; source: other.modelData.face; radii: Qt.vector4d(29, 29, 5, 5) }
                }
                T { anchors.horizontalCenter: parent.horizontalCenter; y: 114; width: Math.min(implicitWidth, 108); role: "serif"; size: 17; color: near.hovered ? Theme.ink : Theme.ink2; text: other.modelData.label }
                Tap { id: near; onClicked: { root.at = other.index; secret.input.forceActiveFocus(); } }
            }
        }

        // ---------------------------------------------------------- etiquetas
        // Cuelgan donde luego estará la barra del escritorio.
        Item {
            id: tags
            anchors.fill: parent
            opacity: 1 - root.ajar
            function flash(): void { linger.restart(); }
            Timer { id: linger; interval: 1600 }

            // Sesión: se despliega hacia abajo con las demás.
            Item {
                id: desk
                x: 14
                y: -60 * (1 - root.phase(0.45, 0.95))
                visible: root.sessions.length > 0
                readonly property bool unfolded: root.sessions.length > 1 && (roam.hovered || linger.running || Array.from({ length: list.count }, (_, i) => list.itemAt(i)?.activeFocus).includes(true))
                width: 42 + 24 + Math.max(90, column.implicitWidth, chosen.implicitWidth)
                height: 38 + (unfolded ? column.implicitHeight + 6 : 0)
                Behavior on height { Move { ms: 420 } }
                HoverHandler { id: roam }
                Plain { color: Theme.paper }
                Sheet { anchors.fill: parent; anchors.topMargin: -14; elevation: 0.34; radii: Qt.vector4d(0, 0, 20, 7) }
                Glyph { x: 14; y: 10; name: "display"; size: 17; color: Theme.ink2 }
                T { id: chosen; x: 42; y: 8; role: "serif"; size: 16; font.italic: true; text: root.sessions[root.session]?.name ?? ""; color: Theme.ink }
                Item {
                    y: 38
                    width: parent.width
                    height: parent.height - y
                    clip: true
                    Column {
                        id: column
                        x: 42
                        Repeater {
                            id: list
                            model: root.sessions
                            T {
                                id: option
                                required property var modelData
                                required property int index
                                height: 26
                                role: "serif"; size: 15
                                activeFocusOnTab: root.sessions.length > 1
                                Keys.onReturnPressed: root.session = index
                                Keys.onSpacePressed: root.session = index
                                font.italic: index === root.session
                                color: index === root.session ? Theme.accent : choose.hovered || activeFocus ? Theme.ink : Theme.ink3
                                text: modelData.name
                                Tap { id: choose; onClicked: { root.session = option.index; secret.input.forceActiveFocus(); } }
                            }
                        }
                    }
                }
            }

            // Teclado y energía.
            Item {
                id: power
                anchors { right: parent.right; rightMargin: 14 }
                y: -60 * (1 - root.phase(0.5, 1))
                visible: row.width > 0
                width: row.width + 28
                height: 38
                Behavior on width { Move { ms: 420 } }
                property string sure: ""
                Timer { id: doubt; interval: 4000; onTriggered: power.sure = "" }
                Plain { color: Theme.paper }
                Sheet { anchors.fill: parent; anchors.topMargin: -14; elevation: 0.34; radii: Qt.vector4d(0, 0, 7, 20) }
                Row {
                    id: row
                    anchors { right: parent.right; rightMargin: 14 }
                    height: parent.height
                    spacing: 6
                    T { visible: power.sure !== ""; anchors.verticalCenter: parent.verticalCenter; rightPadding: 8; role: "serif"; size: 15; font.italic: true; color: Theme.bad; text: power.sure === "restart" ? "Otra vez para reiniciar" : "Otra vez para apagar" }
                    T {
                        id: layout
                        readonly property var all: typeof keyboard !== "undefined" && keyboard.layouts ? keyboard.layouts : []
                        visible: all.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        rightPadding: 8
                        role: "label"; size: 13
                        color: swap.hovered && all.length > 1 ? Theme.ink : Theme.ink2
                        text: (all[keyboard.currentLayout]?.shortName ?? "").toUpperCase()
                        Tap { id: swap; enabled: layout.all.length > 1; onClicked: keyboard.currentLayout = (keyboard.currentLayout + 1) % layout.all.length }
                    }
                    component Key: Item {
                        id: key
                        property string icon
                        property bool grave: false      // pide confirmación
                        signal done()
                        width: 30; height: 30
                        anchors.verticalCenter: parent?.verticalCenter
                        activeFocusOnTab: true
                        function press(): void {
                            if (grave && power.sure !== icon) { power.sure = icon; doubt.restart(); return; }
                            done();
                        }
                        Keys.onReturnPressed: press()
                        Keys.onSpacePressed: press()
                        Sheet { anchors.fill: parent; visible: tap.hovered || key.activeFocus || power.sure === key.icon; radius: 8; petal: 14; color: power.sure === key.icon ? Theme.bad : Theme.raised; border: key.activeFocus ? Theme.accent : Theme.line }
                        Glyph { anchors.centerIn: parent; name: key.icon; size: 17; color: power.sure === key.icon ? Theme.badInk : tap.hovered ? Theme.ink : Theme.ink2 }
                        Tap { id: tap; onClicked: key.press() }
                    }
                    Key { visible: sddm.canSuspend; icon: "sleep"; onDone: sddm.suspend() }
                    Key { visible: sddm.canReboot; icon: "restart"; grave: true; onDone: sddm.reboot() }
                    Key { visible: sddm.canPowerOff; icon: "power"; grave: true; onDone: sddm.powerOff() }
                }
            }
        }
    }

    // Se redibuja una vez por minuto, no por segundo.
    Timer {
        id: clock
        property date now: new Date()
        running: true
        repeat: true
        interval: 60000 - (now.getTime() % 60000) + 40
        onTriggered: now = new Date()
    }
}
