pragma Singleton

// Servidor de notificaciones: avisos en pantalla, historial de la sesión, cuáles quedan sin leer y cuáles esperan.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland

Singleton {
    id: root
    property bool quiet: false              // no molestar
    property bool browsing: false           // el menú está abierto: lo que llega se ve allí
    onBrowsingChanged: if (browsing) withdraw();
    // Cambiar una lista vacía por otra abriría la ventana de los avisos sin nada que enseñar.
    function withdraw(): void { if (popups.length) popups = []; told = []; }
    property var popups: []                 // avisos visibles ahora
    property bool lingering: false          // deja terminar el último gesto antes de cerrar la ventana
    onPopupsChanged: { lingering = true; rest.restart(); }
    Timer { id: rest; interval: 900; onTriggered: root.lingering = false }
    readonly property var history: server.trackedNotifications.values

    // ------------------------------------------------ sin leer
    property var unseen: []                 // identificadores
    readonly property int unread: unseen.length
    signal arrived()
    function fresh(n: var): bool { return n !== null && unseen.includes(n.id); }
    function read(notes: var): void {
        const ids = notes.map(n => n.id), left = unseen.filter(id => !ids.includes(id));
        if (left.length !== unseen.length) unseen = left;
    }

    // ------------------------------------------------ en espera
    // Con algo a pantalla completa, o con la sesión bloqueada, no sale ni suena ninguno, tampoco los urgentes: esperan
    // aquí y al volver se avisa una vez. Nadie pregunta cada poco: lo cuentan Hyprland y el final de hyprlock.
    // Se mira en las ventanas del escritorio a la vista. El dato del propio escritorio (`hasFullscreen`) no distingue «ampliar sin
    // tapar la barra», y con dos cambios seguidos puede quedarse con el anterior.
    readonly property bool covered: Hyprland.focusedMonitor?.activeWorkspace?.toplevels.values.some(t => t.wayland?.fullscreen) ?? false
    property bool locked: false
    readonly property bool busy: covered || locked
    property bool held: false
    property bool away: false               // lo último que se ha quitado es el bloqueo, y no la pantalla completa
    property var waiting: []                // identificadores
    onBusyChanged: busy ? hold() : settle.restart()
    onLockedChanged: away = true
    onCoveredChanged: if (!locked) away = false
    // Un respiro antes de avisar: que la barra ya esté a la vista, y que pasar de una película a otra no cuente como salir.
    Timer { id: settle; interval: 420; onTriggered: root.release() }
    function speaks(n: var): bool { return !quiet || n.urgency === NotificationUrgency.Critical; }   // «no molestar» calla todo salvo lo urgente
    function hold(): void {
        settle.stop();
        if (held) return;
        held = Hush.active = true;
        // Lo que estaba en pantalla sin que nadie lo tocara también espera.
        waiting = [...digest, ...popups.filter(fresh)].map(n => n.id);
        withdraw();
    }
    function release(): void {
        Hush.active = false;
        const left = history.filter(n => waiting.includes(n.id) && fresh(n) && speaks(n)).reverse();
        waiting = [];
        if (left.length && !browsing) {
            // Los urgentes salen enteros. De los demás, uno solo también; de varios, un resumen.
            const loud = left.filter(n => n.urgency === NotificationUrgency.Critical).slice(0, 3), rest = left.filter(n => !loud.includes(n));
            if (loud.length || rest.length === 1) popups = rest.length === 1 ? [...loud, ...rest] : loud;
            if (rest.length > 1) told = rest.map(n => n.id);
            arrived();
            Chime.welcome(left);
        }
        held = false;       // lo último: la ventana de los avisos se abre ya con todo dentro
    }
    property var told: []                   // identificadores de los que cuenta el resumen
    readonly property var digest: told.length ? history.filter(n => told.includes(n.id) && fresh(n)).reverse() : []

    // Vigila el bloqueo hasta que hyprlock termina. `plisse lock` da su número; al arrancar la interfaz se busca por si ya estaba.
    function guardLock(pid: int): void { guard.running = false; guard.pid = pid; guard.running = true; }
    Process {
        id: guard
        property int pid: 0
        running: true
        command: ["sh", "-c", 'p=$1; [ "$p" -gt 0 ] || p=$(pgrep -o -x -u "$(id -u)" hyprlock) || exit 0; echo "$p"; exec waitpid -e "$p"', "sh", pid]
        stdout: SplitParser { onRead: root.locked = true }
        onExited: root.locked = false
    }

    // ------------------------------------------------ por aplicación
    // Las aplicaciones, de la más reciente a la más antigua, y los avisos de cada una igual.
    readonly property var groups: {
        const found = {};
        for (const n of history) {
            const key = keyOf(n);
            if (!found[key]) found[key] = { name: n.appName || "Aviso", notes: [] };
            found[key].notes.unshift(n);
        }
        return found;
    }
    readonly property var senders: Object.keys(groups).sort((a, b) => when(groups[b].notes[0]) - when(groups[a].notes[0]))
    function keyOf(n: var): string { return n.desktopEntry || n.appName || "aviso"; }

    function when(n: var): date { return times[n?.id] ?? new Date(); }
    property var times: ({})
    function ago(n: var, now: date): string {
        const m = Math.floor((now - when(n)) / 60000);
        return m < 1 ? "ahora mismo" : m < 60 ? `hace ${m} min` : when(n).toDateString() === now.toDateString() ? `a las ${clock(n)}` : `${Qt.locale("es_ES").toString(when(n), "ddd d")}, ${clock(n)}`;
    }
    function clock(n: var): string { return Qt.formatTime(when(n), Config.clock24 ? "HH:mm" : "h:mm"); }
    // El texto enriquecido llega de cualquier aplicación: sin imágenes remotas.
    function prose(n: var): string { return (n?.body ?? "").replace(/<img[^>]*>/gi, "").trim().replace(/\n/g, "<br>"); }

    // ------------------------------------------------ qué hacer con ellos
    function dismissPopup(n: var): void { popups = popups.filter(p => p !== n); }
    function discard(notes: var): void { [...notes].forEach(n => n.dismiss()); }
    function clear(): void { discard(history); }
    function main(n: var): var { return n?.actions.find(a => a.identifier === "default") ?? null; }
    function choices(n: var): var { return (n?.actions ?? []).filter(a => a.identifier !== "default" && a.text); }
    function entry(n: var): var { return !n ? null : (n.desktopEntry ? DesktopEntries.byId(n.desktopEntry) : null) ?? (n.appName ? DesktopEntries.heuristicLookup(n.appName) : null); }
    function window(n: var): var {
        const names = [n?.desktopEntry, entry(n)?.id, n?.appName].filter(x => x).map(x => x.toLowerCase());
        return ToplevelManager.toplevels.values.find(t => names.includes((t.appId ?? "").toLowerCase())) ?? null;
    }
    function opens(n: var): bool { return main(n) !== null || window(n) !== null || entry(n) !== null; }
    // Lo que el aviso proponga; si no propone nada, la ventana de su aplicación, y si está cerrada, la aplicación.
    function follow(n: var): bool {
        if (!opens(n)) return false;
        read([n]);
        const act = main(n), open = window(n);
        if (act) act.invoke();
        else if (open) open.activate();
        else entry(n).execute();
        return true;
    }

    NotificationServer {
        id: server
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        imageSupported: true
        persistenceSupported: true
        extraHints: ["sound"]       // quien lo entiende, como Telegram, deja que el sonido lo ponga Plissé
        keepOnReload: true
        onNotification: n => {
            n.tracked = true;
            root.times[n.id] = new Date();
            n.closed.connect(() => { root.dismissPopup(n); root.read([n]); });
            Chime.meet(n);
            if (n.lastGeneration)
                return;
            root.unseen = [...root.unseen, n.id];
            if (root.held) {
                root.waiting = [...root.waiting, n.id].slice(-50);      // de sobra: el historial guarda menos
                Hush.accompany(n);
            } else {
                root.arrived();
                if (root.speaks(n)) {
                    Chime.announce(n);
                    if (!root.browsing)
                        root.popups = [n, ...root.popups.filter(p => p !== n)].slice(0, 4);
                }
            }
            // El historial no crece sin límite.
            root.history.slice(0, Math.max(0, root.history.length - 40)).forEach(old => old.expire());
            // Ni las horas: las de los que ya no están sobran.
            const kept = root.history.map(x => String(x.id));
            Object.keys(root.times).filter(id => !kept.includes(id)).forEach(id => delete root.times[id]);
        }
    }
}
