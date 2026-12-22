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
    readonly property real volume: ready ? sink.audio.volume : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    // A cero no se oye nada: se muestra igual que silenciado.
    readonly property bool silent: muted || !ready || Math.round(volume * 100) <= 0
    readonly property string icon: silent ? "mute" : "volume"
    readonly property bool micReady: mic?.ready && mic?.audio ? true : false
    readonly property real micVolume: micReady ? mic.audio.volume : 0
    readonly property bool micMuted: micReady ? mic.audio.muted : false
    readonly property bool micSilent: micMuted || !micReady || Math.round(micVolume * 100) <= 0
    readonly property string micIcon: micSilent ? "mic-off" : "mic"
    // Último nivel audible: el botón vuelve a él, porque reactivar algo que está a cero no se notaría.
    property real last: 0.3
    property real micLast: 0.3
    onVolumeChanged: if (Math.round(volume * 100) > 0) last = volume
    onMicVolumeChanged: if (Math.round(micVolume * 100) > 0) micLast = micVolume

    function set(v: real): void {
        if (ready) {
            sink.audio.muted = false;
            sink.audio.volume = Math.max(0, Math.min(1, v));
        }
    }
    function nudge(steps: int): void { if (steps) set(volume + steps * 0.04); }
    function toggle(): void { if (ready) flip(sink.audio, silent, last); }

    // A diferencia del sonido, mover el nivel no reactiva un micrófono silenciado: eso solo lo hace su botón.
    function setMic(v: real): void { if (micReady) mic.audio.volume = Math.max(0, Math.min(1, v)); }
    function nudgeMic(steps: int): void { if (steps) setMic(micVolume + steps * 0.04); }
    function toggleMic(): void { if (micReady) flip(mic.audio, micSilent, micLast); }
    function flip(audio: var, off: bool, level: real): void {
        audio.muted = !off;
        if (off && Math.round(audio.volume * 100) <= 0) audio.volume = level;
    }

    PwObjectTracker { objects: [root.sink, root.mic].filter(n => n) }
}
