pragma Singleton

// Cuánto trabaja el equipo. Solo mide mientras alguien mira: con Rendimiento cerrado no queda ningún temporizador.
// Lo sencillo se lee aquí de /proc; sensores, gráfica y aplicaciones los cuenta `plisse perf watch`.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property int every: 2000
    readonly property var kinds: ["cpu", "memory", "graphics", "disk", "network"]
    property string chosen: "cpu"
    property bool watching: false
    property bool ready: false              // ya hubo dos lecturas que comparar
    onWatchingChanged: { before = null; ready = false; if (watching) { details = null; look(); } }

    signal read()                           // hay cifras nuevas
    property var levels: ({ cpu: 0, memory: 0, graphics: 0, disk: 0, network: 0 })     // 0…1
    property var each: []                   // uso de cada hilo, 0…1
    property var memory: ({ total: 0, used: 0, cache: 0, swapTotal: 0, swapUsed: 0 })
    property var disk: ({ read: 0, write: 0 })
    property var network: ({ down: 0, up: 0, received: 0, sent: 0 })
    property var details: null              // lo último que dijo `plisse perf watch`
    readonly property var card: details?.graphics?.[0] ?? null
    readonly property bool cardReads: card !== null && !card.asleep && card.use !== null

    // Disco y red van de unos bytes a gigas: en una escala normal, un vídeo no se vería al lado de una copia.
    readonly property var rungs: ({ disk: { floor: 1e5, top: 3e9 }, network: { floor: 5e3, top: 1.25e8 } })
    function ladder(kind: string, v: real): real { const r = rungs[kind]; return Math.min(1, Math.log(1 + v / r.floor) / Math.log(1 + r.top / r.floor)); }

    property var before: null
    // Entre dos lecturas tiene que pasar un rato: repartir lo de dos segundos en un par de milisegundos daría cifras disparatadas.
    function look(): void {
        const time = Date.now();
        if (before && Math.abs(time - before.time) < 300) return;
        for (const f of [stat, meminfo, diskstats, netdev]) f.reload();
        sample(time);
    }
    function sample(time: real): void {
        const next = { time: time, cpu: [], disk: [0, 0], net: [0, 0] };
        for (const line of stat.text().split("\n")) {
            if (!line.startsWith("cpu")) break;
            const n = line.trim().split(/\s+/).slice(1, 9).map(Number);
            next.cpu.push([n.reduce((a, b) => a + b, 0), n[3] + n[4]]);
        }
        const mem = {};
        for (const line of meminfo.text().split("\n")) { const m = /^(\w+):\s+(\d+)/.exec(line); if (m) mem[m[1]] = Number(m[2]) * 1024; }
        for (const line of diskstats.text().split("\n")) {
            const f = line.trim().split(/\s+/);
            // Solo discos enteros y de verdad: ni particiones ni capas (cifrado, zram, imágenes).
            if (/^(sd[a-z]+|nvme\d+n\d+|vd[a-z]+|hd[a-z]+|mmcblk\d+)$/.test(f[2] ?? "")) { next.disk[0] += Number(f[5]) * 512; next.disk[1] += Number(f[9]) * 512; }
        }
        for (const line of netdev.text().split("\n")) {
            const m = /^\s*([^:\s]+):\s*(.+)$/.exec(line);
            // Las redes virtuales repiten el tráfico de la tarjeta por la que salen.
            if (!m || /^(lo|docker|br-|veth|virbr|vnet|tun|tap|wg|zt|tailscale|podman|sit|dummy)/.test(m[1])) continue;
            const f = m[2].trim().split(/\s+/).map(Number);
            next.net[0] += f[0]; next.net[1] += f[8];
        }
        const old = before;
        before = next;
        if (!mem.MemTotal) return;
        const free = mem.MemAvailable ?? mem.MemFree;
        memory = { total: mem.MemTotal, used: mem.MemTotal - free, cache: Math.max(0, free - mem.MemFree), swapTotal: mem.SwapTotal ?? 0, swapUsed: (mem.SwapTotal ?? 0) - (mem.SwapFree ?? 0) };
        if (!old) return;                   // con una sola lectura no hay diferencias que contar
        const span = Math.max(0.3, (next.time - old.time) / 1000), rate = (a, b) => Math.max(0, a - b) / span;
        const busy = next.cpu.map((c, i) => { const o = old.cpu[i] ?? c, all = c[0] - o[0]; return all > 0 ? Math.max(0, Math.min(1, 1 - (c[1] - o[1]) / all)) : 0; });
        each = busy.slice(1);
        disk = { read: rate(next.disk[0], old.disk[0]), write: rate(next.disk[1], old.disk[1]) };
        network = { down: rate(next.net[0], old.net[0]), up: rate(next.net[1], old.net[1]), received: next.net[0], sent: next.net[1] };
        levels = { cpu: busy[0] ?? 0, memory: memory.used / memory.total, graphics: cardReads ? card.use / 100 : 0, disk: ladder("disk", disk.read + disk.write), network: ladder("network", network.down + network.up) };
        ready = true;
        read();
    }

    // `blockAllReads`: sin eso, tras `reload()` el texto que se obtiene es todavía el de la vez anterior.
    component Source: FileView { preload: false; blockAllReads: true; printErrors: false }
    Source { id: stat; path: "/proc/stat" }
    Source { id: meminfo; path: "/proc/meminfo" }
    Source { id: diskstats; path: "/proc/diskstats" }
    Source { id: netdev; path: "/proc/net/dev" }
    Timer {
        // La segunda lectura, pronto: es la primera que dice algo.
        running: root.watching; repeat: true; interval: root.ready ? root.every + 700 : 450
        id: clock
        onTriggered: root.look()
    }
    Process {
        running: root.watching
        command: [Config.bin, "perf", "watch"]
        stdout: SplitParser { onRead: line => {
            try { root.details = JSON.parse(line); } catch (e) { console.warn("plisse perf:", e); return; }
            // Lo de aquí se lee a la vez: una sola tanda de cifras, un solo redibujado. Si faltara, sigue el temporizador.
            if (root.ready) { root.look(); clock.restart(); }
        } }
    }

    // ------------------------------------------------ cómo se dicen las cantidades
    readonly property var es: Qt.locale("es_ES")
    function num(v: real, digits: int): string { return Number(v).toLocaleString(es, "f", digits); }
    function size(b: real): string { return b >= 1e12 ? num(b / 1e12, 1) + " TB" : b >= 1e10 ? num(b / 1e9, 0) + " GB" : b >= 1e9 ? num(b / 1e9, 1) + " GB" : num(b / 1e6, 0) + " MB"; }
    function amount(b: real): string { return b >= 1e7 ? size(b) : num(b / 1e6, 1) + " MB"; }
    // La memoria se vende en potencias de dos: 16 GB son 16 × 1024³.
    function ram(b: real): string { const g = b / 1073741824; return g >= 10 ? num(g, 0) + " GB" : g >= 1 ? num(g, 1) + " GB" : num(b / 1048576, 0) + " MB"; }
    function speed(b: real): string { return b >= 1e9 ? num(b / 1e9, 1) + " GB/s" : b >= 1e7 ? num(b / 1e6, 0) + " MB/s" : b >= 1e5 ? num(b / 1e6, 1) + " MB/s" : num(b / 1e3, 0) + " KB/s"; }
    // Lo que se lee de un vistazo: cifra y unidad por separado.
    function headline(kind: string): var {
        if (kind === "disk" || kind === "network") {
            const parts = speed(kind === "disk" ? disk.read + disk.write : network.down + network.up).split(" ");
            return { value: parts[0], unit: parts[1] };
        }
        if (kind === "graphics" && !cardReads) return { value: "–", unit: card?.asleep ? "dormida" : "" };
        return { value: String(Math.round((kind === "graphics" ? card.use / 100 : levels[kind]) * 100)), unit: "%" };
    }
}
