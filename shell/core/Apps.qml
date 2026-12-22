pragma Singleton

// Aplicaciones predeterminadas. Quien sabe qué hay instalado y dónde se guarda la elección es `plisse apps`.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var roles: []              // [{ id, name, hint, current, missing, pinned, apart, items }]
    property string failure: ""
    property bool watching: false       // la página está a la vista
    property var queue: []

    function scan(): void { ask([]); }
    function pick(role: string, app: string): void {
        // Se enseña ya; la respuesta de `plisse` confirma o corrige.
        roles = roles.map(r => r.id === role ? Object.assign({}, r, { current: app, missing: "" }) : r);
        ask([role, app]);
    }
    function ask(what: var): void {
        // Las elecciones se atienden en orden; una lectura pendiente sobra si ya hay otra detrás.
        if (job.running) { queue = [...queue.filter(q => q.length), what]; return; }
        job.command = [Config.bin, "apps", ...(what.length ? ["set", ...what] : ["list"]), "--json"];
        job.running = true;
    }
    // Instalar o quitar un programa se nota sin cerrar Ajustes.
    Connections {
        target: DesktopEntries
        function onApplicationsChanged(): void { if (root.watching) root.scan(); }
    }
    Process {
        id: job
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code === 0 && !root.queue.length) {
                try { root.roles = JSON.parse(out.text); root.failure = ""; }
                catch (e) { root.failure = "No se ha podido leer la lista de aplicaciones."; }
            } else if (code !== 0) {
                root.failure = err.text.trim().replace(/^plisse: /, "") || "No se ha podido guardar la elección.";
                if (!root.queue.length && command[2] === "set") root.queue = [[]];
            }
            if (root.queue.length) { const next = root.queue[0]; root.queue = root.queue.slice(1); root.ask(next); }
        }
    }
}
