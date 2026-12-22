// Indicador de volumen y brillo: una tira plisada que se despliega hasta el valor.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.design

Scope {
    id: root
    property string icon: "volume"
    property real value: 0
    property bool dimmed: false
    property bool shown: false
    property real progress: 0
    property bool armed: false          // ignora los valores iniciales al arrancar

    function show(what: string, v: real, off: bool): void {
        icon = what; value = v; dimmed = off;
        if (!armed || Ui.open === "control")
            return;
        shown = true;
        hold.restart();
    }
    Timer { running: true; interval: 2500; onTriggered: root.armed = true }
    Timer { id: hold; interval: 1500; onTriggered: root.shown = false }
    Connections {
        target: Audio
        function onVolumeChanged(): void { root.show(Audio.muted ? "mute" : "volume", Audio.volume, Audio.muted); }
        function onMutedChanged(): void { root.show(Audio.muted ? "mute" : "volume", Audio.volume, Audio.muted); }
        function onMicVolumeChanged(): void { root.show(Audio.micMuted ? "mic-off" : "mic", Audio.micVolume, Audio.micMuted); }
        function onMicMutedChanged(): void { root.show(Audio.micMuted ? "mic-off" : "mic", Audio.micVolume, Audio.micMuted); }
    }
    Connections { target: Brightness; function onValueChanged(): void { root.show("sun", Brightness.value, false); } }

    LazyLoader {
        active: root.shown || root.progress > 0.001
        PanelWindow {
            screen: Ui.focusedScreen()
            color: "transparent"
            anchors.bottom: true
            margins.bottom: 40
            implicitWidth: 400
            implicitHeight: 160
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "plisse-osd"
            mask: Region {}
            NumberAnimation {
                target: root; property: "progress"; running: true
                to: root.shown ? 1 : 0
                duration: Motion.d(root.shown ? 460 : 240)
                easing.type: Easing.BezierSpline
                easing.bezierCurve: root.shown ? Motion.unfold : Motion.fold
                onToChanged: restart()
            }
            Pleat {
                anchors.centerIn: parent
                width: 296; height: 56
                vertical: false
                hinge: 0.5
                folds: 3
                bleed: 40
                progress: root.progress
                Sheet { anchors.fill: parent; elevation: 0.5; radius: 13; petal: 28 }
                Row {
                    anchors.centerIn: parent
                    spacing: 16
                    Glyph { name: root.icon; size: 21; color: root.dimmed ? Theme.ink3 : Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                    Pleats { width: 164; height: 26; count: 22; interactive: false; value: root.value; color: root.dimmed ? Theme.ink3 : Theme.accent; anchors.verticalCenter: parent.verticalCenter }
                    T { width: 34; role: "serif"; size: 19; text: Math.round(root.value * 100); anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }
}
