pragma Singleton

// Todo el sonido, para Ajustes: qué salidas y micrófonos hay, qué aplicaciones suenan y cómo está cada tarjeta.
// Lo que PipeWire deja tocar desde aquí se toca aquí; modos, conectores y destinos los lleva `plisse sound`.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Singleton {
    id: root
    property bool watching: false       // la página está a la vista
    property var facts: ({ cards: [], nodes: {} })
    property string failure: ""

    readonly property var nodes: (Pipewire.nodes?.values ?? []).filter(n => n.audio)
    readonly property var sinks: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var sources: nodes.filter(n => !n.isSink && !n.isStream)
    // Las pruebas y el medidor también son aplicaciones para PipeWire; aquí no pintan nada.
    readonly property var streams: nodes.filter(n => n.isStream && !(n.properties["media.name"] ?? "").startsWith("Prueba") && n.name !== Chime.stream && !/quickshell|peak/i.test(n.name))
    readonly property var playing: streams.filter(n => n.isSink)
    readonly property var recording: streams.filter(n => !n.isSink)
    // Tarjetas que con su modo actual no dan ninguna salida (o ningún micrófono): solo se las puede despertar cambiándolo.
    function asleep(ways: var): var {
        const used = ways.map(n => facts.nodes[n.id]?.card);
        return facts.cards.filter(c => !used.includes(c.id) && c.modes.length > 1);
    }
    function card(node: var): var { return facts.cards.find(c => c.id === facts.nodes[node?.id]?.card) ?? null; }
    function name(node: var): string { return node?.description || node?.nickname || node?.name || ""; }
    function icon(node: var): string {
        const label = (name(node) + " " + (port(node)?.name ?? "") + " " + (node?.name ?? "")).toLowerCase();
        if (/hdmi|displayport|\bdp\b|\btv\b|televis|monitor/.test(label)) return "display";
        if (/head|auricular|casco|airpod|buds/.test(label)) return "headphones";
        if (/bluez/.test(label)) return node.isSink ? "headphones" : "mic";
        return node?.isSink ? "speaker" : "mic";
    }
    function port(node: var): var { const f = facts.nodes[node?.id]; return f?.ports?.find(p => p.index === f.port) ?? null; }

    function choose(node: var): void { node.isSink ? Pipewire.preferredDefaultAudioSink = node : Pipewire.preferredDefaultAudioSource = node; }
    function mode(card: var, index: int): void { ask(["mode", card.id, index]); }
    function setPort(node: var, index: int): void { ask(["port", node.id, index]); }
    function move(stream: var, target: string): void { ask(["move", stream.id, target]); }
    function ask(what: var): void {
        failure = "";
        job.running = false;
        job.command = [Config.bin, "sound", ...what.map(String)];
        job.running = true;
    }

    // Pruebas. Una sola a la vez: pedir otra corta la anterior.
    property string testing: ""         // left | right | both
    function test(side: string, sink: var): void {
        trial.running = false;
        testing = side;
        trial.command = [Config.bin, "sound", "test", side, sink?.name ?? ""];
        trial.running = true;
    }
    property string echo: ""            // grabando | oyendo
    function listen(source: var): void {
        if (loop.running) { loop.running = false; return; }
        loop.command = [Config.bin, "sound", "echo", source?.name ?? ""];
        loop.running = true;
    }
    onWatchingChanged: if (!watching) loop.running = false

    PwObjectTracker { objects: root.watching ? root.nodes : [] }
    Process {
        running: root.watching
        command: [Config.bin, "sound", "watch"]
        stdout: SplitParser { onRead: line => { try { root.facts = JSON.parse(line); } catch (e) { console.warn("plisse sound:", e); } } }
    }
    Process {
        id: job
        stderr: StdioCollector { id: jobSaid }
        onExited: code => { if (code > 0) root.failure = jobSaid.text.trim().replace(/^plisse: /, ""); }
    }
    Process {
        id: trial
        stderr: StdioCollector { id: trialSaid }
        onExited: code => { root.testing = ""; if (code > 0) root.failure = trialSaid.text.trim().replace(/^plisse: /, ""); }
    }
    Process {
        id: loop
        stdout: SplitParser { onRead: line => root.echo = line }
        stderr: StdioCollector { id: loopSaid }
        onExited: code => { root.echo = ""; if (code > 0) root.failure = loopSaid.text.trim().replace(/^plisse: /, ""); }
    }
}
