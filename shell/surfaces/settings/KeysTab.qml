// Atajos reales, leídos de Hyprland: incluye los que haya añadido el usuario. Cada tecla va pegada a lo que hace, y los
// que hacen lo mismo comparten línea. El grupo viene en la descripción, «Grupo › Nombre»; sin él, son del usuario.
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import Quickshell.Io
import qs.core
import qs.design

ColumnLayout {
    id: root
    spacing: 4
    property var binds: []
    property string failure: ""
    // Un grupo por fotograma: la lista llega con la página a medio abrir.
    property int laid: 0
    FrameAnimation { running: root.laid < root.groups.length; onTriggered: root.laid++ }

    readonly property var mods: [[64, "Super"], [4, "Ctrl"], [8, "Alt"], [128, "AltGr"], [1, "⇧"]]
    readonly property var names: ({ left: "←", right: "→", up: "↑", down: "↓", return: "↵", space: "Espacio", comma: ",", period: ".", minus: "-", plus: "+", escape: "Esc", backspace: "Retroceso", delete: "Supr", print: "ImprPant",
        prior: "RePág", next: "AvPág", home: "Inicio", end: "Fin", mouse_down: "Rueda abajo", mouse_up: "Rueda arriba", "mouse:272": "Clic", "mouse:273": "Clic derecho", "mouse:274": "Clic central",
        xf86audioraisevolume: "Vol +", xf86audiolowervolume: "Vol −", xf86audiomute: "Silencio", xf86audiomicmute: "Micro", xf86monbrightnessup: "Brillo +", xf86monbrightnessdown: "Brillo −",
        xf86audioplay: "Play", xf86audiopause: "Pausa", xf86audionext: "Siguiente", xf86audioprev: "Anterior", xf86audiostop: "Detener" })
    function cap(b: var): string {
        const name = names[b.key.toLowerCase()] ?? (b.key.length === 1 ? b.key.toUpperCase() : b.key || "Tecla " + b.keycode);
        return name.replace(/ /g, "\u00a0");
    }
    // Las cuatro flechas y las filas de números se dicen de una vez; lo demás, una combinación por tecla.
    function combos(list: var): var {
        const out = [];
        for (const mask of new Set(list.map(b => b.modmask))) {
            const held = mods.filter(m => mask & m[0]).map(m => m[1]);
            let caps = list.filter(b => b.modmask === mask).map(cap);
            const arrows = caps.filter(c => "←→↑↓".includes(c)), digits = caps.filter(c => /^\d$/.test(c));
            const several = [];
            if (arrows.length === 4) several.push("Flechas");
            if (digits.length > 2) several.push(digits[0] + "…" + digits[digits.length - 1]);
            caps = caps.filter(c => !(arrows.length === 4 && arrows.includes(c)) && !(digits.length > 2 && digits.includes(c)));
            for (const c of [...several, ...caps]) out.push([...held, c].join(" "));
        }
        return out;
    }
    readonly property var groups: {
        const all = new Map();
        binds.forEach((b, i) => {
            const cut = b.description.indexOf(" › ");
            const group = cut < 0 ? "Los tuyos" : b.description.slice(0, cut);
            const name = cut < 0 ? b.description : b.description.slice(cut + 3);
            if (!all.has(group)) all.set(group, new Map());
            const lines = all.get(group), key = name || "#" + i;        // sin nombre no hay con qué juntarlos
            if (!lines.has(key)) lines.set(key, { name: name || "Atajo sin descripción", binds: [] });
            lines.get(key).binds.push(b);
        });
        return [...all].map(([title, lines]) => ({ title: title, lines: [...lines.values()].map(l => ({ name: l.name, combos: combos(l.binds) })) }));
    }

    Process {
        id: reader
        property bool again: false          // recargó mientras se leía: esa lista ya no vale
        running: true
        onExited: if (again) { again = false; running = true; }
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.binds = JSON.parse(text); root.failure = ""; }
                catch (e) { root.failure = "Hyprland no respondió: abre esta página dentro de la sesión."; }
            }
        }
    }
    Connections { target: Hyprland; function onRawEvent(event: var): void { if (event.name === "configreloaded") { if (reader.running) reader.again = true; else reader.running = true; } } }

    T { visible: root.failure !== "" && root.binds.length === 0; color: Theme.ink2; text: root.failure }
    Repeater {
        model: root.groups
        Loader {
            id: section
            required property var modelData
            required property int index
            Layout.fillWidth: true
            active: index < root.laid
            sourceComponent: ColumnLayout {
                spacing: 12
                Heading { text: section.modelData.title }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 28
                    rowSpacing: 11
                    Repeater {
                        model: section.modelData.lines
                        RowLayout {
                            id: line
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredWidth: 100
                            Layout.alignment: Qt.AlignTop
                            spacing: 14
                            Column {
                                Layout.preferredWidth: 142
                                Layout.alignment: Qt.AlignTop
                                spacing: 6
                                Repeater { model: line.modelData.combos; Kbd { required property string modelData; anchors.right: parent.right; keys: modelData; ink: Theme.ink2 } }
                            }
                            T { Layout.fillWidth: true; Layout.alignment: Qt.AlignTop; text: line.modelData.name; wrapMode: Text.WordWrap; maximumLineCount: 3 }
                        }
                    }
                }
            }
        }
    }
}
