pragma Singleton

// Servidor de notificaciones: avisos en pantalla e historial de la sesión.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root
    property bool quiet: false              // no molestar
    property var popups: []                 // avisos visibles ahora
    property bool lingering: false          // deja terminar el último gesto antes de cerrar la ventana
    onPopupsChanged: { lingering = true; rest.restart(); }
    Timer { id: rest; interval: 900; onTriggered: root.lingering = false }
    readonly property var history: server.trackedNotifications.values

    function dismissPopup(n: var): void { popups = popups.filter(p => p !== n); }
    function clear(): void { [...history].forEach(n => n.dismiss()); }
    function when(n: var): date { return times[n.id] ?? new Date(); }
    property var times: ({})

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
            n.closed.connect(() => root.dismissPopup(n));
            if (n.lastGeneration)
                return;
            // «No molestar» calla todo salvo lo crítico.
            if (!root.quiet || n.urgency === NotificationUrgency.Critical)
                root.popups = [n, ...root.popups.filter(p => p !== n)].slice(0, 4);
            // El historial no crece sin límite.
            root.history.slice(0, Math.max(0, root.history.length - 40)).forEach(old => old.expire());
        }
    }
}
