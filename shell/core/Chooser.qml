pragma Singleton

// Selector de archivos. Las aplicaciones se lo piden al escritorio; `plisse portal` lee las carpetas y habla por un
// socket con esto, que guarda en qué punto está la elección. Así la pantalla puede apartarse y volver sin perder nada.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Singleton {
    id: root
    property var ask: null              // lo que se pide; se queda hasta que la pantalla termina de plegarse
    property bool busy: false           // hay alguien esperando respuesta
    property var line: null             // por dónde contestar
    property var waiting: []            // otras peticiones, por orden: [{ line, ask }]
    property bool aside: false          // recogido en su lengüeta
    readonly property string mode: ask?.mode ?? "open"
    readonly property bool dirs: mode === "folder" || mode === "files"
    readonly property bool multiple: ask?.multiple ?? false

    // ------------------------------------------------ dónde se está
    readonly property var nowhere: ({ path: "", crumbs: [], entries: [], rest: 0, error: "", fixed: true })
    property var folder: nowhere
    property var back: []
    property var forward: []
    property string sort: "name"
    property bool down: false
    property bool hidden: false
    property bool tiles: false
    property int filter: 0
    property var choices: ({})

    // ------------------------------------------------ qué se ha elegido
    property string query: ""
    property string name: ""
    property int cursor: -1
    property var marks: ({})            // ruta → fila, si se pueden elegir varios
    property var deep: []               // encontrado en subcarpetas
    property var about: null
    property string confirm: ""         // nombre que ya existe
    property string oops: ""
    property string fill: ""            // lo que falta de la ruta que se escribe
    readonly property bool typing: /^[\/~]/.test(query)
    readonly property var entries: {
        const q = plain(query.trim());
        if (!q || typing) return folder.entries;
        const words = q.split(/\s+/);
        return folder.entries.filter(e => { const n = plain(e.n); return words.every(w => n.includes(w)); }).concat(deep);
    }
    readonly property var picked: cursor >= 0 && cursor < entries.length ? entries[cursor] : null
    readonly property var chosen: {
        const many = Object.keys(marks);
        return many.length ? many : picked ? [path(picked)] : [];
    }
    onQueryChanged: {
        confirm = "";
        fill = "";
        deep = [];
        if (typing) cursor = -1;
        else if (!query) { cursor = held ? folder.entries.findIndex(e => path(e) === held) : -1; held = ""; }
        typing ? say({ type: query }) : seek.restart();
    }
    property string held: ""            // lo elegido entre lo encontrado: sigue elegido al borrar la búsqueda
    onEntriesChanged: if (query && !typing) cursor = entries.length ? 0 : -1
    onPickedChanged: { about = null; if (picked) { peek.restart(); if (query) held = path(picked); } }
    onNameChanged: { confirm = ""; oops = ""; }

    signal arrived(bool again, int way) // ha llegado una carpeta: 1 hacia dentro, -1 hacia fuera
    signal thumbed(string path, string file)
    signal nudged()                     // algo no se puede: la pantalla lo acusa
    property var gate: null             // la pantalla, si está, recoge lo que se ve antes de cambiar de carpeta
    property var thumbs: ({})
    property var asked: ({})            // miniaturas ya pedidas

    function plain(s: string): string { return s.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }
    function address(file: string): string { return file ? "file://" + file.split("/").map(encodeURIComponent).join("/") : ""; }
    readonly property var es: Qt.locale("es_ES")
    function bytes(b: real): string {
        const k = b < 1000 ? 0 : b < 1e6 ? 1 : b < 1e9 ? 2 : b < 1e12 ? 3 : 4, n = b / Math.pow(1000, k);
        return n.toLocaleString(es, "f", k && n < 10 ? 1 : 0) + [" B", " kB", " MB", " GB", " TB"][k];
    }
    function when(t: real, full: var): string {
        const day = new Date(t * 1000), now = new Date();
        const ago = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(day.getFullYear(), day.getMonth(), day.getDate())) / 864e5);
        const hour = Qt.formatTime(day, Config.appearance.clock24 ?? true ? "HH:mm" : "h:mm ap");
        if (ago === 0) return full ? "hoy, " + hour : hour;
        if (ago === 1) return full ? "ayer, " + hour : "ayer";
        return day.toLocaleDateString(es, full ? "d 'de' MMMM 'de' yyyy" : day.getFullYear() === now.getFullYear() ? "d MMM" : "d MMM yyyy");
    }
    function path(row: var): string { return row.p ?? (folder.path === "/" ? "/" : folder.path + "/") + row.n; }
    // Dónde está lo que se ha encontrado en una subcarpeta.
    function where(row: var): string {
        if (!row.p) return "";
        const dir = row.p.slice(0, row.p.lastIndexOf("/")) || "/", base = folder.path === "/" ? "/" : folder.path + "/";
        const home = Quickshell.env("HOME");
        return dir.startsWith(base) ? dir.slice(base.length) : dir === home || dir.startsWith(home + "/") ? "~" + dir.slice(home.length) : dir;
    }
    function say(order: var): void { if (line?.connected) { line.write(JSON.stringify(order) + "\n"); line.flush(); } }

    // ------------------------------------------------ moverse
    function go(where: string, pick: var): void {
        if (folder.path && where !== folder.path) { back = [...back.slice(-40), folder.path]; forward = []; }
        say({ go: where, pick: pick ?? "" });
    }
    function step(d: int): void {
        const from = d < 0 ? back : forward;
        if (!from.length) return;
        const where = from[from.length - 1];
        if (d < 0) { back = back.slice(0, -1); forward = [...forward, folder.path]; }
        else { forward = forward.slice(0, -1); back = [...back, folder.path]; }
        say({ go: where, pick: folder.path.split("/").pop() });
    }
    function up(): void {
        if (folder.path === "/" || !folder.path.startsWith("/")) return;
        const cut = folder.path.lastIndexOf("/");
        go(folder.path.slice(0, cut) || "/", folder.path.slice(cut + 1));
    }
    function order(by: string): void {
        // La primera vez, lo que se suele buscar: por nombre desde la A; por fecha o tamaño, lo mayor.
        down = sort === by ? !down : by !== "name";
        sort = by;
        say({ sort: by, down: down });
    }
    function reveal(on: bool): void { hidden = on; say({ hidden: on }); }
    function lay(as: bool): void { tiles = as; say({ tiles: as }); }
    function sift(i: int): void { filter = i; say({ filter: i, name: mode === "save" ? name : "" }); }
    function thumb(row: var): void {
        const p = path(row);
        if (asked[p]) return;
        asked[p] = true;
        say({ thumb: p });
    }

    // ------------------------------------------------ elegir
    function mark(row: var, on: var): void {
        const next = Object.assign({}, marks), p = path(row);
        if (on ?? !next[p]) next[p] = row; else delete next[p];
        marks = next;
    }
    function span(from: int, to: int): void {
        const next = {};
        for (let i = Math.max(0, Math.min(from, to)); i <= Math.max(from, to) && i < entries.length; i++)
            if (dirs || entries[i].s >= 0) next[path(entries[i])] = entries[i];
        marks = next;
    }
    function open(row: var): void {
        if (row.s < 0) go(path(row));
        else if (mode === "save") { name = row.n; accept(false); }
        else if (!dirs) say({ accept: [path(row)] });
    }
    function accept(sure: bool): void {
        oops = "";
        if (mode === "save") say({ accept: [], name: name, sure: sure, choices: choices });
        else if (typing) say({ accept: [query], choices: choices });
        else if (dirs || chosen.length) say({ accept: chosen, choices: choices });
        else nudged();
    }
    function cancel(): void { say({ cancel: true }); close(); }

    Timer { id: seek; interval: 160; onTriggered: root.say({ find: root.typing ? "" : root.query }) }
    Timer { id: peek; interval: 70; onTriggered: if (root.picked) root.say({ look: root.path(root.picked) }) }

    // ------------------------------------------------ la otra punta
    function begin(from: var, what: var): void {
        // Quien pide es la ventana que se está usando; no todas las aplicaciones dicen su nombre.
        what.from = what.app || (ToplevelManager.activeToplevel?.appId ?? "");
        line = from;
        folder = nowhere; back = []; forward = []; query = ""; cursor = -1; marks = {}; deep = []; about = null; confirm = ""; oops = ""; aside = false;
        name = what.name; filter = what.filter; sort = what.sort; down = what.down; hidden = what.hidden; tiles = what.tiles;
        const given = {};
        for (const c of what.choices) given[c.id] = c.value;
        choices = given;
        ask = what;
        busy = true;
        say({ ready: true });
        Ui.show("files");
    }
    function close(): void {
        line = null;
        busy = false;
        if (Ui.open === "files") Ui.hide(); else forget();
        aside = false;
        if (waiting.length) next.start();
    }
    // Una carpeta con miles de archivos no se queda en memoria.
    function forget(): void {
        if (busy) return;
        ask = null; folder = nowhere; cursor = -1; marks = {}; deep = []; about = null; thumbs = {}; asked = {}; query = ""; name = "";
    }
    // La siguiente petición espera a que la anterior termine de plegarse.
    Timer {
        id: next
        interval: Motion.d(420) + 20
        onTriggered: {
            if (root.busy || !root.waiting.length) return;
            const [first, ...rest] = root.waiting;
            root.waiting = rest;
            root.begin(first.line, first.ask);
            for (const m of first.after) root.heard(first.line, m);
        }
    }
    function heard(from: var, message: string): void {
        let m;
        try { m = JSON.parse(message); } catch (e) { return; }
        if (m.ask) {
            if (!busy && !next.running) { begin(from, m.ask); return; }
            waiting = [...waiting, { line: from, ask: m.ask, after: [] }];
            from.write('{"ready":true}\n');
            return;
        }
        if (from !== line) { waiting.find(w => w.line === from)?.after.push(message); return; }
        if (m.folder) enter(m.folder);
        else if (m.found) { if (m.found.query === query) deep = m.found.entries; }
        else if (m.about) { if (picked && path(picked) === m.about.path) about = m.about; }
        else if (m.thumb) { thumbs[m.thumb[0]] = m.thumb[1]; thumbed(m.thumb[0], m.thumb[1]); }
        else if (m.confirm) confirm = m.confirm;
        else if (m.oops) { oops = m.oops; nudged(); }
        else if (m.name) name = m.name;
        else if (m.fill !== undefined) { if (m.for === query) fill = m.fill; }
    }
    function enter(found: var): void {
        if (found.again) {
            // La misma carpeta, que ha cambiado: lo elegido sigue elegido.
            const was = picked ? picked.n : "", kept = {};
            folder = found;
            for (const e of found.entries) if (marks[path(e)]) kept[path(e)] = e;
            marks = kept;
            cursor = was ? entries.findIndex(e => e.n === was) : -1;
            arrived(true, 0);
            return;
        }
        const from = folder.path, way = from && (from + "/").startsWith(found.path === "/" ? "/" : found.path + "/") ? -1 : 1;
        const put = () => {
            thumbs = {}; asked = {}; marks = {}; deep = []; confirm = ""; oops = "";
            cursor = -1;
            query = "";
            folder = found;
            cursor = found.pick ? entries.findIndex(e => e.n === found.pick) : -1;
            arrived(false, way);
        };
        gate && from ? gate(put) : put();
    }
    SocketServer {
        id: server
        active: true
        path: (Quickshell.env("XDG_RUNTIME_DIR") ?? "/tmp") + "/plisse-files.sock"
        handler: Socket {
            id: socket
            parser: SplitParser { onRead: message => root.heard(socket, message) }
            onConnectedChanged: {
                if (connected) return;
                root.waiting = root.waiting.filter(w => w.line !== socket);
                if (root.line === socket) root.close();
                tidy.restart();
            }
        }
    }
    // Quickshell guarda cada conexión hasta que se cierra el servidor: al quedarse sin trabajo se abre de nuevo y las suelta.
    Timer {
        id: tidy
        interval: 1500
        onTriggered: if (!root.busy && !root.waiting.length) { server.active = false; server.active = true; }
    }
    // Otra pantalla se ha puesto delante: al cerrarse, el selector vuelve.
    Connections {
        target: Ui
        function onOpenChanged(): void {
            if (Ui.open === "" && root.busy && !root.aside) Qt.callLater(() => { if (Ui.open === "" && root.busy && !root.aside) Ui.show("files"); });
        }
    }
    function tuck(): void { aside = true; Ui.hide(); }
    function untuck(): void { aside = false; Ui.show("files"); }
}
