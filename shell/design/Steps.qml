// Convierte la rueda y el touchpad en pasos enteros: un golpe de rueda, o un trecho de dos dedos.
// Sin esto, un gesto corto del touchpad (decenas de avisos) llevaría el volumen de punta a punta.
import QtQuick
import qs.core

QtObject {
    property real travel: 18            // píxeles de touchpad por paso
    property bool level: true           // ajusta una cantidad: dedos hacia arriba, más
    property real rest: 0
    function take(e: var): int {
        const pick = d => Math.abs(d.x) > Math.abs(d.y) ? d.x : d.y;
        const touch = e.phase !== Qt.NoScrollPhase;
        const moved = touch ? pick(e.pixelDelta) / travel * (level && Touch.natural ? -1 : 1) : pick(e.angleDelta) / 120;
        rest = (rest * moved < 0 ? 0 : rest) + moved;
        const whole = Math.trunc(rest);
        rest -= whole;
        return whole;
    }
}
