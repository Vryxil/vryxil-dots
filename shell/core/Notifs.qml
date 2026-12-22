pragma Singleton

// Servidor de notificaciones: avisos en pantalla, historial de la sesión y cuáles quedan sin leer.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland

Singleton {
    id: root
    property bool quiet: false              // no molestar
    property bool browsing: false           // el menú está abierto: lo que llega se ve allí
    onBrowsingChanged: if (browsing) popups = []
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
        keepOnReload: true
        onNotification: n => {
            n.tracked = true;
            root.times[n.id] = new Date();
            n.closed.connect(() => { root.dismissPopup(n); root.read([n]); });
            if (n.lastGeneration)
                return;
            root.unseen = [...root.unseen, n.id];
            root.arrived();
            // «No molestar» calla todo salvo lo crítico.
            if (!root.browsing && (!root.quiet || n.urgency === NotificationUrgency.Critical))
                root.popups = [n, ...root.popups.filter(p => p !== n)].slice(0, 4);
            // El historial no crece sin límite.
            root.history.slice(0, Math.max(0, root.history.length - 40)).forEach(old => old.expire());
            // Ni las horas: las de los que ya no están sobran.
            const kept = root.history.map(x => String(x.id));
            Object.keys(root.times).filter(id => !kept.includes(id)).forEach(id => delete root.times[id]);
        }
    }
}
