pragma Singleton

// Perfiles de energía y de dónde sale la corriente. Avisan los servicios: aquí no se pregunta nada cada poco.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root
    readonly property var kinds: ["saver", "balanced", "performance"]
    readonly property var names: ({ saver: "Ahorro", balanced: "Equilibrado", performance: "Rendimiento" })

    // Nombrar `PowerProfiles` ya arranca power-profiles-daemon, y eso detendría a TLP si es quien manda. Por eso antes
    // se pregunta a `plisse energy`, que además lo despierta al entrar: así vuelve el perfil que estaba elegido.
    property var state: null                // null hasta la primera respuesta
    readonly property bool ready: state?.ready ?? false
    readonly property string real: ready ? kinds[PowerProfiles.profile] : ""
    property string asked: ""               // pedido y todavía sin confirmar
    readonly property string profile: asked || real
    property string failure: ""
    readonly property string slowed: !ready || real !== "performance" ? "" : ({ [PerformanceDegradationReason.LapDetected]: "Frenado: el equipo está sobre las piernas", [PerformanceDegradationReason.HighTemperature]: "Frenado: el equipo está caliente" })[PowerProfiles.degradationReason] ?? ""
    readonly property var holds: ready ? PowerProfiles.holds : []
    readonly property string holder: holds.length ? DesktopEntries.byId(holds[0].applicationId)?.name ?? holds[0].applicationId : ""

    function can(kind: string): bool { return ready && (kind !== "performance" || PowerProfiles.hasPerformanceProfile); }
    function look(): void { failure = ""; if (!ready && !probe.running) probe.running = true; }
    function choose(kind: string): void {
        if (!can(kind) || kind === profile) return;
        failure = "";
        settle.stop();
        asked = kind;
        if (!job.running) job.send();
    }
    onRealChanged: if (real === asked && !job.running) asked = "";

    // Por qué no se puede elegir, cuando no se puede.
    readonly property var excuse: {
        const s = state, twin = ({ TLP: "tlp-pd", TuneD: "tuned-ppd" })[s?.rival];
        if (s?.rival) return { title: `La energía la lleva ${s.rival}`, command: twin ? `sudo pacman -S --needed ${twin}` : "",
            text: twin ? `Puedes seguir usándolo y elegir perfil desde aquí con el paquete ${twin}.` : "Decide por su cuenta. Mientras esté en marcha, aquí no hay nada que elegir." };
        if (!s?.service) return { title: "Falta quien lleve la energía", text: "Los perfiles los pone power-profiles-daemon y no está instalado.", command: "sudo pacman -S --needed power-profiles-daemon" };
        return { title: "El servicio no responde", text: `${s.service} está instalado, pero no ha arrancado. Esto dice por qué:`, command: `systemctl status ${s.service}` };
    }

    Process {
        id: probe
        command: [Config.bin, "energy", "status", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { root.state = JSON.parse(text); } catch (e) {} } }
    }
    // Si el sistema rechaza el cambio, `PowerProfiles.profile = …` se queda con el valor pedido y no avisa.
    Process {
        id: job
        property string kind
        function send(): void { kind = root.asked; running = true; }
        command: ["busctl", "--system", "--timeout=8", "set-property", "org.freedesktop.UPower.PowerProfiles", "/org/freedesktop/UPower/PowerProfiles",
            "org.freedesktop.UPower.PowerProfiles", "ActiveProfile", "s", kind === "saver" ? "power-saver" : kind]
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code) {
                root.asked = "";
                root.failure = /authori|permission|denied/i.test(err.text) ? "El sistema no ha dado permiso para cambiarlo." : "No se ha podido cambiar el perfil. " + err.text.trim().slice(-120);
            } else if (root.asked && root.asked !== kind) send();       // se eligió otro mientras tanto
            else settle.restart();
        }
    }
    Timer { id: settle; interval: 500; onTriggered: root.asked = "" }

    // ------------------------------------------------ corriente
    readonly property var battery: UPower.displayDevice?.isLaptopBattery ? UPower.displayDevice : null
    function span(s: real): string {
        const m = Math.round(s / 60), h = Math.floor(m / 60);
        return h ? `${h} h` + (m % 60 ? ` ${m % 60} min` : "") : `${m} min`;
    }
    readonly property string supply: {
        const b = battery;
        if (!b) return "";
        if (b.state === UPowerDeviceState.FullyCharged || b.percentage > 0.995) return "Cargada";
        if (!UPower.onBattery) return b.timeToFull > 0 ? `Cargando, ${span(b.timeToFull)} para llenarse` : "Con el cable puesto";
        const spends = Math.abs(b.changeRate) >= 0.5 ? `gasta ${Math.round(Math.abs(b.changeRate))} W` : "";
        return [b.timeToEmpty > 0 ? `Quedan ${span(b.timeToEmpty)}` : "Con batería", spends].filter(Boolean).join(" · ");
    }
}
