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
    readonly property bool micReady: mic?.ready && mic?.audio ? true : false
    readonly property real micVolume: micReady ? mic.audio.volume : 0
    readonly property bool micMuted: micReady ? mic.audio.muted : false

    function set(v: real): void {
        if (ready) {
            sink.audio.muted = false;
            sink.audio.volume = Math.max(0, Math.min(1, v));
        }
    }
    function nudge(steps: int): void { if (steps) set(volume + steps * 0.04); }
    function toggle(): void { if (ready) sink.audio.muted = !sink.audio.muted; }

    // A diferencia del sonido, mover el nivel no reactiva un micrófono silenciado: eso solo lo hace su botón.
    function setMic(v: real): void { if (micReady) mic.audio.volume = Math.max(0, Math.min(1, v)); }
    function nudgeMic(steps: int): void { if (steps) setMic(micVolume + steps * 0.04); }
    function toggleMic(): void { if (micReady) mic.audio.muted = !mic.audio.muted; }

    PwObjectTracker { objects: [root.sink, root.mic].filter(n => n) }
}
