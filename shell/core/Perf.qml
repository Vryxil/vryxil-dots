pragma Singleton

// Cuánto trabaja el equipo. Lee cuatro archivos de /proc cada dos segundos y guarda los dos últimos minutos,
// para que al abrir Rendimiento ya haya historia que contar. Lo caro (sensores, gráfica, aplicaciones) lo mide
// `plisse perf watch`, que solo existe mientras la pantalla está abierta.
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    readonly property int every: 2000
    readonly property int depth: 64
    readonly property var kinds: ["cpu", "memory", "graphics", "disk", "network"]
    property string chosen: "cpu"
    property bool watching: false

    property int tick: 0
    property var past: ({ cpu: blank(), memory: blank(), graphics: blank(), disk: blank(), network: blank() })     // 0…1; -1, sin lectura
    property var each: []                   // uso de cada hilo, 0…1
    property var memory: ({ total: 0, used: 0, cache: 0, swapTotal: 0, swapUsed: 0 })
    property var disk: ({ read: 0, write: 0 })
    property var network: ({ down: 0, up: 0, received: 0, sent: 0 })
    property var details: null              // lo último que dijo `plisse perf watch`
    readonly property var card: details?.graphics?.[0] ?? null
    readonly property real temperature: details?.cpu?.temperature ?? -1

    function blank(): var { return new Array(depth).fill(-1); }
    function now(kind: string): real { return Math.max(0, past[kind][depth - 1]); }
    // Disco y red van de unos bytes a gigas: en una escala normal, un vídeo no se vería al lado de una copia.
    readonly property var rungs: ({ disk: { floor: 1e5, top: 3e9 }, network: { floor: 5e3, top: 1.25e8 } })
    function ladder(kind: string, v: real): real { const r = rungs[kind]; return Math.min(1, Math.log(1 + v / r.floor) / Math.log(1 + r.top / r.floor)); }
    // El camino de vuelta: qué cifra corresponde a una altura de la sierra.
    function worth(kind: string, h: real): var {
        const r = rungs[kind];
        if (!r) return { value: String(Math.round(h * 100)), unit: "%" };
        const parts = speed(r.floor * (Math.exp(h * Math.log(1 + r.top / r.floor)) - 1)).split(" ");
        return { value: parts[0], unit: parts[1] };
    }

    property var before: null
    function sample(): void {
        const next = { time: Date.now(), cpu: [], disk: [0, 0], net: [0, 0] };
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
        if (!old) return;
        const span = Math.max(0.2, (next.time - old.time) / 1000), rate = (a, b) => Math.max(0, a - b) / span;
        const busy = next.cpu.map((c, i) => { const o = old.cpu[i] ?? c, all = c[0] - o[0]; return all > 0 ? Math.max(0, Math.min(1, 1 - (c[1] - o[1]) / all)) : 0; });
        each = busy.slice(1);
        disk = { read: rate(next.disk[0], old.disk[0]), write: rate(next.disk[1], old.disk[1]) };
        network = { down: rate(next.net[0], old.net[0]), up: rate(next.net[1], old.net[1]), received: next.net[0], sent: next.net[1] };
        // Tras suspender el equipo, el hueco no se rellena con una media: la historia empieza de nuevo.
        const lost = span > 30, add = (list, v) => lost ? [...blank().slice(1), v] : [...list.slice(1), v];
        past = {
            cpu: add(past.cpu, busy[0] ?? 0),
            memory: add(past.memory, memory.used / memory.total),
            graphics: add(past.graphics, watching && (card?.use ?? null) !== null ? card.use / 100 : -1),
            disk: add(past.disk, ladder("disk", disk.read + disk.write)),
            network: add(past.network, ladder("network", network.down + network.up))
        };
        tick++;
    }

    component Source: FileView { blockLoading: true; printErrors: false }
    Source { id: stat; path: "/proc/stat" }
    Source { id: meminfo; path: "/proc/meminfo" }
    Source { id: diskstats; path: "/proc/diskstats" }
    Source { id: netdev; path: "/proc/net/dev" }
    Timer {
        running: true; repeat: true; triggeredOnStart: true; interval: root.every
        onTriggered: { for (const f of [stat, meminfo, diskstats, netdev]) f.reload(); root.sample(); }
    }
    Process {
        running: root.watching
        command: [Config.bin, "perf", "watch"]
        stdout: SplitParser { onRead: line => { try { root.details = JSON.parse(line); } catch (e) { console.warn("plisse perf:", e); } } }
    }

    // ------------------------------------------------ cómo se dicen las cantidades
    readonly property var es: Qt.locale("es_ES")
    function num(v: real, digits: int): string { return Number(v).toLocaleString(es, "f", digits); }
    function size(b: real): string { return b >= 1e12 ? num(b / 1e12, 1) + " TB" : b >= 1e10 ? num(b / 1e9, 0) + " GB" : b >= 1e9 ? num(b / 1e9, 1) + " GB" : num(b / 1e6, 0) + " MB"; }
    // La memoria se vende en potencias de dos: 16 GB son 16 × 1024³.
    function ram(b: real): string { const g = b / 1073741824; return g >= 10 ? num(g, 0) + " GB" : g >= 1 ? num(g, 1) + " GB" : num(b / 1048576, 0) + " MB"; }
    function speed(b: real): string { return b >= 1e9 ? num(b / 1e9, 1) + " GB/s" : b >= 1e7 ? num(b / 1e6, 0) + " MB/s" : b >= 1e5 ? num(b / 1e6, 1) + " MB/s" : num(b / 1e3, 0) + " KB/s"; }
    // Lo que se lee de un vistazo: cifra y unidad por separado.
    function headline(kind: string): var {
        if (kind === "disk" || kind === "network") {
            const parts = speed(kind === "disk" ? disk.read + disk.write : network.down + network.up).split(" ");
            return { value: parts[0], unit: parts[1] };
        }
        if (kind === "graphics" && (card === null || card.asleep || card.use === null)) return { value: card?.asleep ? "zzz" : "–", unit: "" };
        return { value: String(Math.round((kind === "graphics" ? card.use / 100 : now(kind)) * 100)), unit: "%" };
    }
}
