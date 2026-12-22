"""Rendimiento: lo que hay que mirar mientras la pantalla está abierta.

El uso de procesador, memoria, disco y red lo lee la propia interfaz de /proc. Esto añade lo que sale más caro o
hay que buscar: temperaturas, frecuencia, gráfica, discos y qué aplicaciones gastan más. Solo vive mientras se mira.
"""

from __future__ import annotations

import ctypes
import json
import os
import re
import signal
import sys
import time
from pathlib import Path
from collections.abc import Callable
from typing import Any

from .process import tie

EVERY = 2.0
DRIVES = re.compile(r"(sd[a-z]+|nvme\d+n\d+|vd[a-z]+|hd[a-z]+|mmcblk\d+)$")       # discos enteros, como en Perf.qml
RUNTIMES = re.compile(r"^(python|node|electron|java|perl|ruby|bash|zsh|fish|sh|dash|wine|mono|bwrap)[\d.]*(-preloader)?$")


def root(path: str) -> Path:
    return Path(os.environ.get("PLISSE_SYSROOT", "/")) / path


def text(path: Path) -> str:
    try:
        return path.read_text(errors="replace").strip()
    except OSError:
        return ""


def number(path: Path, scale: float = 1) -> float | None:
    raw = text(path)
    return int(raw) / scale if re.fullmatch(r"-?\d+", raw) else None


# ---------------------------------------------------------------- procesador
def tidy(name: str) -> str:
    """«12th Gen Intel(R) Core(TM) i7-1260P CPU @ 2.10GHz» → «Intel Core i7-1260P»."""
    name = re.sub(r"\((R|TM|tm)\)|®|™", "", name)
    name = re.sub(r"\bCPU\b|@.*$|\b\d+th Gen\b|\b\w+-Core Processor\b|\bProcessor\b|\bw/ .*$|\bwith Radeon.*$", "", name)
    return re.sub(r"\s+", " ", name).strip()


def cpu_facts() -> dict[str, Any]:
    info = text(root("proc/cpuinfo"))
    name = re.search(r"^(?:model name|Model|Hardware)\s*:\s*(.+)$", info, re.M)
    cores = {(p, c) for p, c in re.findall(r"^physical id\s*:\s*(\d+)[\s\S]*?^core id\s*:\s*(\d+)", info, re.M)}
    threads = len(re.findall(r"^processor\s*:", info, re.M))
    top = number(root("sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq"), 1000)
    return {"name": tidy(name[1]) if name else "Procesador", "cores": len(cores) or threads, "threads": threads, "top": top}


def frequency() -> float | None:
    seen = [f for p in root("sys/devices/system/cpu").glob("cpu[0-9]*/cpufreq/scaling_cur_freq") if (f := number(p, 1000))]
    if not seen:
        seen = [float(v) for v in re.findall(r"^cpu MHz\s*:\s*([\d.]+)", text(root("proc/cpuinfo")), re.M)]
    return round(sum(seen) / len(seen)) if seen else None


def temperature() -> float | None:
    """La del encapsulado del procesador; si no hay sensor propio, la zona térmica que más se le parece."""
    for chip in sorted(root("sys/class/hwmon").glob("hwmon*")):
        if text(chip / "name") not in ("coretemp", "k10temp", "zenpower", "cpu_thermal", "cpu-thermal"):
            continue
        labels = {text(p): p.with_name(p.name.replace("_label", "_input")) for p in chip.glob("temp*_label")}
        best = next((labels[n] for n in ("Package id 0", "Tdie", "Tctl") if n in labels), chip / "temp1_input")
        if (value := number(best, 1000)) is not None:
            return round(value)
    zones = {text(z / "type"): z / "temp" for z in root("sys/class/thermal").glob("thermal_zone*")}
    for kind in ("x86_pkg_temp", "cpu-thermal", "cpu_thermal", "acpitz"):
        if kind in zones and (value := number(zones[kind], 1000)) is not None and value > 0:
            return round(value)
    return None


# ---------------------------------------------------------------- gráfica
def _pci_name(device: Path) -> str:
    vendor, model, revision = (text(device / n).removeprefix("0x").lower() for n in ("vendor", "device", "revision"))
    for line in text(root("usr/share/libdrm/amdgpu.ids")).splitlines() if vendor == "1002" else []:
        parts = [p.strip() for p in line.split(",")]
        if len(parts) == 3 and parts[0].lower() == model and parts[1].lower() == revision.zfill(2):
            return parts[2]
    inside = False
    try:
        with open(root("usr/share/hwdata/pci.ids"), errors="replace") as ids:
            for line in ids:
                if not line.startswith(("\t", "#")):
                    inside = line.startswith(vendor)
                elif inside and line.startswith("\t" + model):
                    full = line.split(None, 1)[1].strip()
                    return re.sub(r".*\[(.+?)\].*", r"\1", full)
    except OSError:
        pass
    return {"8086": "Gráfica Intel", "1002": "Gráfica AMD", "10de": "Gráfica NVIDIA"}.get(vendor, "Gráfica")


class Graphics:
    """Cada fabricante lo cuenta a su manera. A una gráfica dormida no se le pregunta: contestar la despertaría."""

    def __init__(self) -> None:
        self.idle: dict[str, tuple[float, float]] = {}
        self.driver: Nvidia | None = None
        self.cards = []
        for card in sorted(root("sys/class/drm").glob("card[0-9]*")):
            device = card / "device"
            vendor = text(device / "vendor")
            if re.fullmatch(r"card\d+", card.name) and vendor:
                self.cards.append((card, device, vendor, _pci_name(device)))

    def read(self) -> list[dict[str, Any]]:
        out = []
        for card, device, vendor, name in self.cards:
            row: dict[str, Any] = {"name": name, "asleep": text(device / "power/runtime_status") == "suspended", "use": None}
            if not row["asleep"]:
                row |= self._nvidia(device) if vendor == "0x10de" else self._amd(device) if vendor == "0x1002" else self._intel(card, device)
            out.append(row)
        # Delante, la que está trabajando.
        return sorted(out, key=lambda r: (r["asleep"], r["use"] is None, -(r.get("memoryTotal") or 0)))

    def _amd(self, device: Path) -> dict[str, Any]:
        sensor = next(iter(device.glob("hwmon/hwmon*")), device)
        return {"use": number(device / "gpu_busy_percent"), "memoryUsed": number(device / "mem_info_vram_used"), "memoryTotal": number(device / "mem_info_vram_total"),
                "temperature": number(sensor / "temp1_input", 1000), "frequency": number(sensor / "freq1_input", 1e6),
                "watts": number(sensor / "power1_average", 1e6) or number(sensor / "power1_input", 1e6)}

    def _intel(self, card: Path, device: Path) -> dict[str, Any]:
        # Intel no publica el uso: se deduce del tiempo que ha pasado dormida entre dos lecturas.
        rest = next((p for p in (card / "gt/gt0/rc6_residency_ms", card / "power/rc6_residency_ms", device / "tile0/gt0/gtidle/idle_residency_ms") if p.exists()), None)
        use = None
        if rest and (slept := number(rest)) is not None:
            now = time.monotonic() * 1000
            if str(card) in self.idle:
                before, then = self.idle[str(card)]
                use = max(0, min(100, 100 * (1 - (slept - before) / max(1, now - then))))
            self.idle[str(card)] = (slept, now)
        speed = next((p for p in (card / "gt_act_freq_mhz", device / "tile0/gt0/freq0/act_freq") if p.exists()), None)
        return {"use": use, "frequency": number(speed) if speed else None}

    def _nvidia(self, device: Path) -> dict[str, Any]:
        if self.driver is None:
            self.driver = Nvidia()
        return self.driver.read(device.resolve().name)


class Memory(ctypes.Structure):
    _fields_ = [("total", ctypes.c_ulonglong), ("free", ctypes.c_ulonglong), ("used", ctypes.c_ulonglong)]


class Nvidia:
    """Habla con el controlador por su biblioteca (NVML): lanzar `nvidia-smi` cada dos segundos gasta más que lo que mide."""

    def __init__(self) -> None:
        self.lib = None
        try:
            lib = ctypes.CDLL("libnvidia-ml.so.1")
            if lib.nvmlInit_v2() == 0:
                self.lib = lib
        except (OSError, AttributeError):
            pass

    def read(self, address: str) -> dict[str, Any]:
        if self.lib is None:
            return {}
        card = ctypes.c_void_p()
        if self.lib.nvmlDeviceGetHandleByPciBusId_v2(address.encode(), ctypes.byref(card)) != 0:
            return {}

        def ask(name: str, kind: Any, take: Callable[[Any], Any], *before: Any) -> Any:
            """Cada modelo contesta a unas cosas y a otras no: lo que no contesta queda en None."""
            out = kind()
            return take(out) if getattr(self.lib, name)(card, *before, ctypes.byref(out)) == 0 else None

        used, total = ask("nvmlDeviceGetMemoryInfo", Memory, lambda m: (m.used, m.total)) or (None, None)
        out = {"use": ask("nvmlDeviceGetUtilizationRates", ctypes.c_uint * 2, lambda r: r[0]), "memoryUsed": used, "memoryTotal": total,
               "temperature": ask("nvmlDeviceGetTemperature", ctypes.c_uint, lambda v: v.value, 0),
               "frequency": ask("nvmlDeviceGetClockInfo", ctypes.c_uint, lambda v: v.value, 1),
               "watts": ask("nvmlDeviceGetPowerUsage", ctypes.c_uint, lambda v: v.value / 1000)}
        name = ctypes.create_string_buffer(96)
        if self.lib.nvmlDeviceGetName(card, name, 96) == 0 and name.value:
            out["name"] = name.value.decode(errors="replace").removeprefix("NVIDIA ")
        return out


# ---------------------------------------------------------------- discos y red
def places() -> list[dict[str, Any]]:
    """Discos montados, uno por dispositivo: los subvolúmenes de Btrfs comparten el mismo espacio."""
    seen: dict[str, str] = {}
    for line in text(root("proc/self/mounts")).splitlines():
        device, path, kind = line.split(" ")[:3]
        path = path.replace("\\040", " ")
        if not device.startswith("/dev/") or device.startswith("/dev/loop") or kind in ("squashfs", "erofs", "iso9660"):
            continue
        if device not in seen or len(path) < len(seen[device]):
            seen[device] = path
    out = []
    for path in seen.values():
        try:
            room = os.statvfs(path)
        except OSError:
            continue
        total = room.f_blocks * room.f_frsize
        if total > 64 * 1048576:
            out.append({"path": path, "used": total - room.f_bfree * room.f_frsize, "total": total})
    return sorted(out, key=lambda p: (p["path"] != "/", -p["total"]))[:4]


def interface() -> str:
    rows = [line.split() for line in text(root("proc/net/route")).splitlines()[1:]]
    ways = sorted((int(r[6]), r[0]) for r in rows if len(r) > 6 and r[1] == "00000000")
    return ways[0][1] if ways else ""


def carried() -> int:
    """Todo lo leído y escrito en los discos desde el arranque, en bytes."""
    rows = [line.split() for line in text(root("proc/diskstats")).splitlines()]
    return sum((int(r[5]) + int(r[9])) * 512 for r in rows if len(r) > 9 and DRIVES.match(r[2]))


# ---------------------------------------------------------------- aplicaciones
class Programs:
    """Suma los procesos de cada aplicación: un navegador son veinte procesos, pero se cierra uno.

    Procesador y memoria son los de ahora. El disco se acumula desde la primera lectura: suele usarse a ráfagas, y
    quien escribió hace diez segundos ya no estaría en la lista cuando se mira.
    """

    def __init__(self) -> None:
        self.names: dict[tuple[int, str], str] = {}
        self.before: dict[tuple[int, str], int] = {}
        self.asked: dict[tuple[int, str], int] = {}
        self.moved: dict[str, int] = {}
        self.disk = carried()
        self.clock = 0
        self.page = os.sysconf("SC_PAGE_SIZE")

    def _name(self, folder: str, comm: str) -> str:
        try:
            exe = os.path.basename(os.readlink(f"{folder}/exe")).removesuffix(" (deleted)")
        except OSError:
            return comm
        exe = re.sub(r"^\.(.+)-wrapped$", r"\1", exe)
        if not RUNTIMES.match(exe):
            return exe
        if not RUNTIMES.match(comm):
            return comm
        try:
            with open(f"{folder}/cmdline", "rb") as f:
                words = f.read(4096).decode(errors="replace").split("\0")[1:]
        except OSError:
            return comm
        script = next((w for w in words if w and not w.startswith("-")), "")
        return os.path.splitext(os.path.basename(script))[0] or comm

    @staticmethod
    def _asked(folder: str) -> int:
        """Lo que un proceso ha pedido al disco. El núcleo solo lo cuenta de los propios."""
        try:
            with open(f"{folder}/io") as f:
                io = dict(line.split(": ") for line in f.read().splitlines())
            return int(io["read_bytes"]) + max(0, int(io["write_bytes"]) - int(io["cancelled_write_bytes"]))
        except (OSError, KeyError, ValueError):
            return 0

    def _drive(self) -> list[dict[str, Any]]:
        # Lo que no es de nadie conocido es del sistema: servicios, registros y el propio sistema de archivos.
        rest = carried() - self.disk - sum(self.moved.values())
        book = sorted((self.moved | {"": rest}).items(), key=lambda i: -i[1])
        return [{"name": n, "value": v} for n, v in book[:4] if v >= 100_000]

    def read(self) -> dict[str, list[dict[str, Any]]]:
        folder = str(root("proc"))
        total = sum(map(int, text(root("proc/stat")).split("\n", 1)[0].split()[1:9]))
        spent, held, now, names, asked = {}, {}, {}, {}, {}
        fresh = not self.before
        for pid in os.listdir(folder):
            if not pid.isdigit():
                continue
            try:
                with open(f"{folder}/{pid}/stat") as f:
                    raw = f.read()
                with open(f"{folder}/{pid}/statm") as f:
                    pages = f.read().split()
            except OSError:
                continue
            cut = raw.rfind(")")
            row = raw[cut + 2:].split()
            if row[1] == "2" or pid == "2":
                continue                        # hilos del núcleo
            key = (int(pid), row[19])
            name = names[key] = self.names.get(key) or self._name(f"{folder}/{pid}", raw[raw.find("(") + 1:cut])
            now[key] = int(row[11]) + int(row[12])
            spent[name] = spent.get(name, 0) + max(0, now[key] - self.before.get(key, now[key]))
            asked[key] = self._asked(f"{folder}/{pid}")
            if (more := asked[key] - self.asked.get(key, asked[key] if fresh else 0)) > 0:
                self.moved[name] = self.moved.get(name, 0) + more
            held[name] = held.get(name, 0) + (int(pages[1]) - int(pages[2])) * self.page        # sin lo compartido
        passed = max(1, total - self.clock)
        self.names, self.before, self.asked, self.clock = names, now, asked, total
        first = lambda book, scale: [{"name": n, "value": round(v * scale, 2)} for n, v in sorted(book.items(), key=lambda i: -i[1])[:4] if v]
        return {"cpu": [] if fresh else first(spent, 100 / passed), "memory": first(held, 1), "disk": self._drive()}


# ---------------------------------------------------------------- lectura
class Meter:
    def __init__(self) -> None:
        self.facts, self.graphics, self.programs = cpu_facts(), Graphics(), Programs()

    def read(self) -> dict[str, Any]:
        load = text(root("proc/loadavg")).split()[:1]
        return {"cpu": self.facts | {"frequency": frequency(), "temperature": temperature(), "load": float(load[0]) if load else None},
                "graphics": self.graphics.read(), "places": places(), "interface": interface(), "programs": self.programs.read()}


def watch() -> None:
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    tie()
    meter = Meter()
    wait = 0.7                                  # la segunda lectura, pronto: hasta entonces no hay diferencias que contar
    try:
        while True:
            print(json.dumps(meter.read(), ensure_ascii=False), flush=True)
            time.sleep(wait)
            wait = EVERY
    except BrokenPipeError:
        os.dup2(os.open(os.devnull, os.O_WRONLY), 1)


def once() -> dict[str, Any]:
    meter = Meter()
    meter.read()
    time.sleep(0.8)
    return meter.read()
