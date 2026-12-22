// El fondo de pantalla, uno por monitor. El nuevo se despliega como una cortina
// plisada sobre el anterior; terminado el gesto solo queda una imagen en memoria.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.core
import qs.design

Variants {
    model: Quickshell.screens
    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        color: Theme.ground
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "plisse-backdrop"

        readonly property string wanted: Wallpapers.current.render ?? ""
        readonly property string style: Motion.none ? "none" : !Motion.full ? "veil" : (Config.wallpapers.transition ?? "pleat")
        readonly property bool cover: (Config.wallpapers.fit ?? "cover") === "cover"
        property bool firstIsTop: false
        readonly property Item top: firstIsTop ? a : b
        readonly property Item below: firstIsTop ? b : a
        property real t: 1

        // Parallax: el fondo se desliza un poco según el escritorio en que estés.
        readonly property bool parallax: Motion.full && (Config.wallpapers.parallax ?? true) && cover
        readonly property int workspace: Math.max(1, Math.min(10, Hyprland.monitorFor(screen)?.activeWorkspace?.id ?? 1))
        property real drift: parallax ? (workspace - 1) / 9 - 0.5 : 0
        Behavior on drift { Move { ms: 900; curve: Motion.glide } }

        onWantedChanged: swap()
        Component.onCompleted: swap()

        function swap(): void {
            if (!wanted || top.path === wanted)
                return;
            anim.stop();
            t = 1;
            below.path = wanted;        // se carga detrás; el gesto empieza cuando está lista
        }
        function ready(which: Item): void {
            if (which.path !== wanted || which === top)
                return;
            const first = top.path === "";
            const settled = Wallpapers.settled === screen.name;
            firstIsTop = !firstIsTop;
            if (settled)
                Wallpapers.settled = "";    // la galería espera esta señal para retirarse
            if (first || settled || style === "none") {
                t = 1;
                below.path = "";
                return;
            }
            t = 0;
            anim.restart();
        }

        NumberAnimation {
            id: anim
            target: win
            property: "t"
            from: 0; to: 1
            duration: Motion.d(win.style === "pleat" ? 1250 : 700)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: win.style === "pleat" ? [0.3, 0.0, 0.12, 1, 1, 1] : Motion.glide
            onFinished: win.below.path = ""
        }

        component Slide: Item {
            id: slide
            property string path
            readonly property bool front: win.top === slide
            readonly property bool curtain: front && win.style === "pleat" && win.t < 1
            anchors.fill: parent
            z: front ? 1 : 0
            visible: path !== ""
            Pleat {
                anchors.fill: parent
                progress: slide.curtain ? win.t : 1
                folds: Math.max(5, Math.round(win.width / 260 / (hinge === 0.5 ? 2 : 1)))
                vertical: false
                hinge: Wallpapers.direction === 0 ? 0.5 : Wallpapers.direction > 0 ? 1 : 0
                stagger: 0.55
                strength: 0.8
                opacity: slide.front && win.style === "veil" ? win.t : 1
                Image {
                    readonly property real over: win.parallax ? 1.03 : 1
                    width: win.width * over
                    height: win.height * over
                    x: (win.width - width) * (0.5 + win.drift)
                    y: (win.height - height) / 2
                    source: slide.path
                    fillMode: win.cover ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                    autoTransform: true
                    asynchronous: true
                    cache: false
                    // Nunca se decodifica más de lo que la pantalla puede mostrar.
                    sourceSize: Qt.size(Math.ceil(width * win.devicePixelRatio), Math.ceil(height * win.devicePixelRatio))
                    onStatusChanged: {
                        if (status === Image.Ready)
                            win.ready(slide);
                        else if (status === Image.Error && slide.path)
                            console.warn("No se pudo mostrar", slide.path);
                    }
                }
            }
            // La hoja que se va queda en penumbra bajo los pliegues.
            Rectangle {
                anchors.fill: parent
                visible: !slide.front && win.t < 1
                color: Theme.shadow
                opacity: 0.45 * Math.min(1, win.t * 2)
            }
        }
        Slide { id: a }
        Slide { id: b }
    }
}
