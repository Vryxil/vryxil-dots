// Desplazamiento con rueda y touchpad para cualquier Flickable: Glide { id: glide; view: lista }
// Los dos dedos llevan la hoja pegada y al soltarla sigue con inercia; la rueda la desliza hasta su sitio.
// Se atiende todo tipo de dispositivo: por defecto Qt solo escucha a los ratones.
import QtQuick
import qs.core

WheelHandler {
    id: root
    required property Flickable view
    readonly property real top: view.originY
    readonly property real bottom: top + Math.max(0, view.contentHeight - view.height)
    readonly property bool busy: slide.running || coast.running
    property real aim: 0                // adónde se dirige
    property var trail: []              // últimos movimientos de los dedos, para saber con qué impulso se sueltan

    function limit(y: real): real { return Math.max(top, Math.min(bottom, y)); }
    function halt(): void { slide.stop(); coast.stop(); }
    function go(y: real, ms: int): void {
        halt();
        aim = limit(y);
        slide.ms = ms;
        slide.to = aim;
        slide.start();
    }
    // El freno es exponencial: arranca justo a la velocidad que traían los dedos.
    function release(): void {
        const now = Date.now(), recent = trail.filter(p => now - p.t < 90);
        trail = [];
        if (Motion.none || recent.length < 2 || now - recent[recent.length - 1].t > 50)
            return;
        const speed = recent.reduce((sum, p) => sum + p.d, 0) / (now - recent[0].t + 8);
        const path = limit(view.contentY + speed * (Motion.full ? 270 : 130)) - view.contentY;
        if (Math.abs(speed) < 0.12 || Math.abs(path) < 1)
            return;
        coast.to = aim = view.contentY + path;
        coast.duration = Math.max(120, Math.min(2200, 6.93 * path / speed));
        coast.start();
    }

    acceptedDevices: PointerDevice.AllDevices
    onWheel: e => {
        // En Wayland la rueda también trae píxeles: lo que distingue a los dedos es que el gesto tiene fases.
        if (e.phase !== Qt.NoScrollPhase) {
            if (!e.pixelDelta.y) return;
            const step = -e.pixelDelta.y * 1.4;     // compensa el 0,7 que aplica Hyprland al touchpad
            halt();
            trail = [...trail.slice(-12), { t: Date.now(), d: step }];
            view.contentY = limit(view.contentY + step);
        } else if (e.angleDelta.y) {
            // Se suma al destino, no a la posición: los pasos seguidos o muy pequeños no se pierden.
            go((slide.running ? aim : view.contentY) - e.angleDelta.y * 0.9, 380);
        }
    }
    onActiveChanged: if (!active) release()
    // Si el contenido encoge, la hoja no se queda en el vacío.
    onBottomChanged: if (view.contentY > bottom && !view.moving) { halt(); view.contentY = bottom; }

    readonly property Move slide: Move { target: root.view; property: "contentY" }
    readonly property NumberAnimation coast: NumberAnimation { target: root.view; property: "contentY"; easing.type: Easing.OutExpo }
}
