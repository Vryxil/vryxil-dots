pragma Singleton

// El sonido que hacen por su cuenta las aplicaciones cuyos avisos esperan. Como no lo pone Plissé, se calla en PipeWire: solo la
// salida que se abre a la vez que llega el aviso, y solo unos segundos. Lo que ya sonaba (música, vídeo, llamadas) no se toca.
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root
    property bool active: false             // los avisos esperan; el resto del tiempo no se mira nada
    readonly property int together: 1500    // separación máxima entre un aviso y su sonido, en cualquier orden
    readonly property int span: 4000        // ningún aviso suena más; lo que siga después es otra cosa y vuelve a oírse

    // Salidas recién abiertas. `ours`: ha servido para un aviso; `mute`: está callada ahora, hasta `until`.
    property var outs: []                   // { node, born, ours, mute, until, look }
    property var notes: []                  // avisos recién llegados: { names, at }

    function plain(names: var): var { return names.map(n => String(n ?? "").toLowerCase().replace(/[\s._-]+/g, "")).filter(n => n.length > 2); }
    function namesOf(n: var): var { return plain([n.appName, n.desktopEntry, Notifs.entry(n)?.name]); }
    function accompany(n: var): void {
        if (Chime.plays(n)) return;         // callarlo sería callar la música
        const now = Date.now();
        notes = [...notes.filter(x => now - x.at < together), { names: namesOf(n), at: now }];
        outs.forEach(weigh);
    }
    // ¿Es de quien avisa? Las órdenes sueltas que hacen sonar un archivo y los programas hechos con Electron no dicen de quién son.
    function belongs(node: var, names: var): bool {
        const p = node.properties;
        return /^(event|notification)$/i.test(p["media.role"] ?? "") || /^(electron\d*|pacat|pw-cat|aplay|ffplay)$/.test(p["application.process.binary"] ?? "") || named(node, names);
    }
    function named(node: var, names: var): bool {
        const p = node.properties;
        return plain([p["application.name"], p["application.process.binary"], p["application.id"], p["pipewire.access.portal.app_id"], node.name])
            .some(a => names.some(b => a === b || (Math.min(a.length, b.length) > 3 && (a.includes(b) || b.includes(a)))));
    }
    function weigh(out: var): void {
        const now = Date.now();
        if (!notes.some(x => now - x.at < together && (out.ours || Math.abs(x.at - out.born) < together) && belongs(out.node, x.names))) return;
        if (!out.mute) soften(out.node, true);
        out.ours = out.mute = pending = true;
        out.until = now + span;
    }
    // `softMute` es un silencio aparte del que se pone en el mezclador, y WirePlumber no lo guarda para la próxima vez. Pero al
    // usarlo PipeWire deja de mirar el volumen de la aplicación, también al quitarlo: se vuelve a él repitiendo el silencio normal.
    function soften(node: var, on: bool): void {
        Quickshell.execDetached(["pw-cli", "set-param", String(node.id), "Props", on ? "{ softMute: true }" : `{ mute: ${node.audio?.muted ?? false} }`]);
    }

    Connections {
        target: Pipewire.nodes
        enabled: root.active || root.outs.length > 0
        function onObjectInsertedPost(node: var): void {
            if (!root.active || !node.isStream || !node.isSink || node.name === Chime.stream) return;
            const out = { node: node, born: Date.now(), ours: false, mute: false, until: 0 };
            out.look = () => root.weigh(out);
            node.propertiesChanged.connect(out.look);
            root.outs = [...root.outs, out];
            root.pending = true;
        }
        // Quickshell avisa cuando la salida ya no existe: no dice cuál era, pero la que ha muerto se queda sin número.
        function onObjectRemovedPost(): void { if (root.outs.some(o => o.node.id === undefined)) root.outs = root.outs.filter(o => o.node.id !== undefined); }
    }
    PwObjectTracker { objects: root.outs.map(o => o.node) }

    // Devuelve el sonido a su hora y olvida las salidas que no eran de ningún aviso. Las que sí lo eran se recuerdan mientras
    // dure la espera, porque hay aplicaciones que usan la misma para el siguiente.
    property bool pending: false
    onActiveChanged: if (!active) pending = outs.length > 0
    Timer {
        running: root.pending
        repeat: true
        interval: 1000
        onTriggered: {
            const now = Date.now(), done = o => !o.mute && (!root.active || (!o.ours && now - o.born > root.together));
            root.outs.filter(o => o.mute && o.until < now).forEach(o => { root.soften(o.node, false); o.mute = false; });
            const gone = root.outs.filter(done);
            gone.forEach(o => o.node.propertiesChanged.disconnect(o.look));
            if (gone.length) root.outs = root.outs.filter(o => !done(o));
            root.pending = root.outs.some(o => o.mute || !o.ours);
        }
    }
}
