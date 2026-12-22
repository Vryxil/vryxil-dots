pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var mic: Pipewire.defaultAudioSource
    readonly property bool ready: sink?.ready && sink?.audio ? true : false
    readonly property real volume: ready ? sink.audio.volume : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    readonly property bool micMuted: mic?.ready && mic?.audio ? mic.audio.muted : false

    function set(v: real): void {
        if (ready) {
            sink.audio.muted = false;
            sink.audio.volume = Math.max(0, Math.min(1, v));
        }
    }
    function toggle(): void { if (ready) sink.audio.muted = !sink.audio.muted; }

    PwObjectTracker { objects: [root.sink, root.mic].filter(n => n) }
}
