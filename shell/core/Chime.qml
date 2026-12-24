pragma Singleton

// El sonido de los avisos. Lo pone Plissé y no cada aplicación, así que calla cuando los avisos esperan y suena una vez al volver.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire

Singleton {
    id: root
    readonly property var prefs: Config.data.sounds ?? ({})
    readonly property bool enabled: prefs.enabled ?? true
    readonly property int volume: prefs.volume ?? 80
    readonly property var always: prefs.always ?? []
    readonly property var never: prefs.never ?? []
    readonly property string stream: "plisse-aviso"     // así se llama en PipeWire: no es de ninguna aplicación

    // ------------------------------------------------ hacerlo sonar
    readonly property var weight: ({ toque: 0, aviso: 1, regreso: 1, urgente: 2 })
    property real last: 0
    property int loud: 0
    // Varios avisos a la vez suenan una sola vez, salvo que llegue algo más importante.
    function ring(name: string, own: string): void {
        const now = Date.now();
        if (!enabled || (now - last < 1200 && weight[name] <= loud)) return;
        last = now;
        loud = weight[name];
        play(name, own);
    }
    // `own`: un sonido de la aplicación, que puede estar en una carpeta que desde aquí no se ve.
    function play(name: string, own: string): void {
        const ours = Quickshell.shellPath(`sounds/${name}.oga`);
        const player = ["pw-cat", "-p", "--media-role", "Notification", "--latency", "20ms", "--volume", Math.pow(volume / 100, 3).toFixed(4),
            "-P", JSON.stringify({ "node.name": stream, "application.name": "Plissé", "media.name": "Aviso", "state.restore-props": false })];
        Quickshell.execDetached(own ? ["sh", "-c", 'f=$1; [ -r "$f" ] || f=$2; shift 2; exec "$@" "$f"', "sh", own, ours, ...player] : [...player, ours]);
    }

    // ------------------------------------------------ quién avisa
    // Se apunta aparte del historial: un aviso se va al descartarlo, o cuando su aplicación lo retira, como hace Telegram al leer el
    // chat, y con él se iría de Ajustes la aplicación. Solo se escribe cuando avisa una nueva.
    property var known: ({})                // aplicación → nombre
    function meet(n: var): void {
        const key = Notifs.keyOf(n);
        if (known[key] !== undefined || mute(n)) return;
        const next = Object.assign({}, known, { [key]: n.appName || key });
        Object.keys(next).slice(0, -60).forEach(old => delete next[old]);
        known = next;
        roll.setText(JSON.stringify(known) + "\n");
    }

    // ------------------------------------------------ a quién le toca
    function rule(key: string): string { return always.includes(key) ? "always" : never.includes(key) ? "never" : "auto"; }
    function choose(key: string, as: string): void {
        for (const list of ["always", "never"]) {
            const next = root[list].filter(k => k !== key);
            if (as === list) next.push(key);
            if (next.length !== root[list].length) Config.set("sounds", list, next);
        }
        if (as === "auto") learn(key, false);
    }
    // Un reproductor avisa de la canción que empieza: no se le pisa.
    function plays(n: var): bool { return Notifs.entry(n)?.categories.some(c => /^(AudioVideo|Audio|Music|Player)$/.test(c)) ?? false; }
    // Los que se sustituyen a sí mismos, como el del volumen, no son noticias.
    function mute(n: var): bool { return n.hints["x-canonical-private-synchronous"] !== undefined; }
    // Los tonos que Telegram pone a un chat concreto se respetan: los ha elegido alguien. El suyo de fábrica se cambia por el nuestro.
    function own(n: var): string { const f = String(n.hints["sound-file"] ?? ""); return /^\/.*\/TD_[0-9A-F]+\.wav$/.test(f) ? f : ""; }
    function voice(n: var): string { return n.urgency === NotificationUrgency.Critical ? "urgente" : n.urgency === NotificationUrgency.Low ? "toque" : "aviso"; }

    function announce(n: var): void {
        const key = Notifs.keyOf(n), as = rule(key);
        if (as === "never" || mute(n)) return;
        if (as === "auto") {
            if (n.hints["suppress-sound"] || plays(n)) return;
            if (hears(n, key)) return;
        }
        ring(voice(n), own(n));
    }
    // Al volver de la pantalla completa o del bloqueo. Lo que cada aplicación hiciera sonar entonces se calló: ahora suena Plissé
    // una vez por todas, también por las que normalmente suenan solas.
    function welcome(notes: var): void {
        const due = notes.filter(n => rule(Notifs.keyOf(n)) !== "never" && !mute(n) && !plays(n));
        if (due.length) ring(due.some(n => voice(n) === "urgente") ? "urgente" : due.length > 1 ? "regreso" : "aviso", "");
    }

    // ------------------------------------------------ las que ya suenan solas
    // Discord, por ejemplo, avisa y hace su propio ruido. Se la oye: si a la vez que un aviso suyo se abre y se cierra una salida de
    // sonido corta, es que suena sola, y desde entonces Plissé no la dobla. Si pasan tres avisos sin que suene, vuelve a sonar Plissé.
    readonly property int together: 1500
    readonly property int brief: 12000      // un vídeo dura más
    property var solo: ({})                 // las que suenan solas: { aplicación: true }
    property var missed: ({})               // aplicación → { times, at }: avisos seguidos en los que no se la ha oído
    property var opened: []                 // salidas recientes: { id, born }
    property var due: []                    // avisos recientes: { key, names, at }
    property var suspects: []               // { node, born, notes, key }
    function learn(key: string, on: bool): void {
        delete missed[key];
        if ((solo[key] ?? false) === on) return;
        const next = Object.assign({}, solo);
        if (on) next[key] = true; else delete next[key];
        solo = next;
        memory.setText(JSON.stringify(next) + "\n");
    }
    // Apunta el aviso para escuchar qué pasa a su alrededor, y dice si es de una de las que suenan solas.
    function hears(n: var, key: string): bool {
        const now = Date.now(), note = { key: key, names: Hush.namesOf(n), at: now };
        due = [...due.filter(d => now - d.at < together), note];
        for (const o of opened.filter(o => now - o.born < together)) suspect(o, [note]);
        if (!solo[key]) return false;
        // Una ráfaga cuenta como uno: hasta que no se cierra su salida no se sabe si ha sonado.
        const miss = missed[key] ?? { times: 0, at: 0 };
        if (now - miss.at < brief + together) return true;
        if (miss.times >= 3) { learn(key, false); return false; }
        missed[key] = { times: miss.times + 1, at: now };
        return true;
    }
    function suspect(o: var, notes: var): void {
        const node = Pipewire.nodes.values.find(n => n.id === o.id), known = suspects.find(s => s.node === node);
        if (!node) return;
        if (known) { known.notes.push(...notes); known.look(); return; }
        const s = { node: node, born: o.born, notes: notes, key: "" };
        // De quién es solo se sabe mientras vive, y sus datos llegan un momento después. Ha de llevar el nombre de quien avisa: culpar
        // a otra la dejaría muda. A los programas hechos con Electron, que no lo llevan, se les cree si no ha avisado nadie más.
        s.look = () => {
            if (node.id === undefined) return;
            const keys = [...new Set(s.notes.map(n => n.key))], nameless = /^electron\d*$/.test(node.properties["application.process.binary"] ?? "");
            s.key = s.notes.find(n => Hush.named(node, n.names))?.key ?? (nameless && keys.length === 1 ? keys[0] : "");
        };
        node.propertiesChanged.connect(s.look);
        s.look();
        suspects = [...suspects, s];
        tired.restart();
    }
    function drop(gone: var): void {
        if (!gone.length) return;
        suspects = suspects.filter(s => !gone.includes(s));
        gone.forEach(s => { if (s.node?.id !== undefined) s.node.propertiesChanged.disconnect(s.look); });
    }
    Timer { id: tired; interval: root.brief; onTriggered: root.drop(root.suspects) }
    Connections {
        target: Pipewire.nodes
        enabled: root.enabled && !Notifs.held
        function onObjectInsertedPost(node: var): void {
            if (!node.isStream || !node.isSink || node.name === root.stream) return;
            const now = Date.now(), o = { id: node.id, born: now };
            root.opened = [...root.opened.filter(x => now - x.born < root.together), o];
            const notes = root.due.filter(d => now - d.at < root.together);
            if (notes.length) root.suspect(o, notes);
        }
        function onObjectRemovedPost(): void {
            const gone = root.suspects.filter(s => s.node?.id === undefined), now = Date.now();
            for (const s of gone) if (s.key && now - s.born < root.brief) root.learn(s.key, true);
            root.drop(gone);
        }
    }
    PwObjectTracker { objects: root.suspects.map(s => s.node).filter(n => n) }
    FileView { id: memory; path: Config.stateDir + "/sounds.json"; blockLoading: true; printErrors: false }
    FileView { id: roll; path: Config.stateDir + "/senders.json"; blockLoading: true; printErrors: false }
    // Se leen aquí, y no cuando avisen de que están: esto se crea al llegar el primer aviso, que ya tiene que contar con ellos.
    function recall(file: var): var { try { return JSON.parse(file.text()) ?? {}; } catch (e) { return {}; } }
    Component.onCompleted: { solo = recall(memory); known = recall(roll); }
}
