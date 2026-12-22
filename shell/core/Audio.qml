pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink
    // Quickshell no sabe manejar las fuentes virtuales (EasyEffects): las entrega sin audio.
    // Si la predeterminada es una de ellas, se maneja el micrófono físico.
    readonly property var mic: {
        const chosen = Pipewire.defaultAudioSource;
        return chosen?.audio ? chosen : (Pipewire.nodes?.values ?? []).find(n => n.audio && !n.isSink && !n.isStream) ?? null;
    }
    readonly property bool ready: sink?.ready && sink?.audio ? true : false
    readonly property real volume: ready ? level(sink.audio) : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    // A cero no se oye nada: se muestra igual que silenciado.
    readonly property bool silent: muted || !ready || Math.round(volume * 100) <= 0
    readonly property string icon: silent ? "mute" : "volume"
    readonly property bool micReady: mic?.ready && mic?.audio ? true : false
    readonly property real micVolume: micReady ? level(mic.audio) : 0
    readonly property bool micMuted: micReady ? mic.audio.muted : false
    readonly property bool micSilent: micMuted || !micReady || Math.round(micVolume * 100) <= 0
    readonly property string micIcon: micSilent ? "mic-off" : "mic"
    // Último nivel audible: el botón vuelve a él, porque reactivar algo que está a cero no se notaría.
    property real last: 0.3
    property real micLast: 0.3
    onVolumeChanged: if (Math.round(volume * 100) > 0) last = volume
    onMicVolumeChanged: if (Math.round(micVolume * 100) > 0) micLast = micVolume

    // El nivel es el del canal más alto. La media, que es lo que da Quickshell, engaña cuando el sonido está
    // inclinado hacia un lado: con todo a la izquierda diría 50 %, y subirla a 100 pondría ese lado al doble.
    function level(audio: var): real { return audio?.volumes?.length ? Math.max(...audio.volumes) : 0; }
    function setLevel(audio: var, v: real): void {
        const now = level(audio), to = Math.max(0, Math.min(1, v));
        // Desde cero no queda proporción que conservar: se recupera la inclinación que tenía.
        audio.volumes = now > 0 ? audio.volumes.map(c => c * to / now) : lean(audio, to, leans[key(audio)] ?? 0);
    }

    // Equilibrio: -1 todo a la izquierda, 1 todo a la derecha. En equipos con más altavoces se inclina cada lado entero.
    readonly property var lefts: [PwAudioChannel.FrontLeft, PwAudioChannel.FrontLeftCenter, PwAudioChannel.FrontLeftWide, PwAudioChannel.FrontLeftHigh, PwAudioChannel.SideLeft, PwAudioChannel.RearLeft, PwAudioChannel.RearLeftCenter, PwAudioChannel.TopFrontLeft, PwAudioChannel.TopSideLeft, PwAudioChannel.TopRearLeft]
    readonly property var rights: [PwAudioChannel.FrontRight, PwAudioChannel.FrontRightCenter, PwAudioChannel.FrontRightWide, PwAudioChannel.FrontRightHigh, PwAudioChannel.SideRight, PwAudioChannel.RearRight, PwAudioChannel.RearRightCenter, PwAudioChannel.TopFrontRight, PwAudioChannel.TopSideRight, PwAudioChannel.TopRearRight]
    property var leans: ({})
    function key(audio: var): string { return String((Pipewire.nodes?.values ?? []).find(n => n.audio === audio)?.name ?? ""); }
    function sided(audio: var): bool { return Array.from(audio?.channels ?? []).some(c => lefts.includes(c)) && Array.from(audio?.channels ?? []).some(c => rights.includes(c)); }
    function balance(audio: var): real {
        const all = Array.from(audio?.channels ?? []);
        const l = audio?.volumes?.[all.findIndex(c => lefts.includes(c))] ?? 0, r = audio?.volumes?.[all.findIndex(c => rights.includes(c))] ?? 0;
        if (l <= 0 && r <= 0) return leans[key(audio)] ?? 0;
        return l >= r ? r / l - 1 : 1 - l / r;
    }
    function lean(audio: var, top: real, b: real): var {
        return Array.from(audio.channels).map(c => top * (lefts.includes(c) ? Math.min(1, 1 - b) : rights.includes(c) ? Math.min(1, 1 + b) : 1));
    }
    function setBalance(audio: var, b: real): void {
        const to = Math.abs(b) < 0.04 ? 0 : Math.max(-1, Math.min(1, b));      // el centro atrae
        leans = Object.assign({}, leans, { [key(audio)]: to });
        audio.volumes = lean(audio, level(audio), to);
    }

    function set(v: real): void {
        if (ready) {
            sink.audio.muted = false;
            setLevel(sink.audio, v);
        }
    }
    function nudge(steps: int): void { if (steps) set(volume + steps * 0.04); }
    function toggle(): void { if (ready) flip(sink.audio, silent, last); }

    // A diferencia del sonido, mover el nivel no reactiva un micrófono silenciado: eso solo lo hace su botón.
    function setMic(v: real): void { if (micReady) setLevel(mic.audio, v); }
    function nudgeMic(steps: int): void { if (steps) setMic(micVolume + steps * 0.04); }
    function toggleMic(): void { if (micReady) flip(mic.audio, micSilent, micLast); }
    function flip(audio: var, off: bool, back: real): void {
        audio.muted = !off;
        if (off && Math.round(level(audio) * 100) <= 0) setLevel(audio, back);
    }

    PwObjectTracker { objects: [root.sink, root.mic].filter(n => n) }
}
