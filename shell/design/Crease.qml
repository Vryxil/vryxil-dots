// El gesto de un pliegue: Crease on openness { ms: 520 }. Al abrir, el tiempo va parejo, porque cada cara ya frena al
// estirarse. Al recoger desanda el mismo camino, más deprisa, y el último pliegue cede nada más pedirlo.
import QtQuick
import qs.core

Behavior {
    id: root
    property int ms: 520                            // abrir
    // Recoger. Con esta proporción, si una fila se cierra mientras otra se abre, lo que suelta la primera lo toma la segunda.
    property int back: Math.round(ms * 0.7)
    property bool opening: true
    property real way: 1                            // si se le da la vuelta a medio gesto, solo dura lo que queda por recorrer
    // Se avisa antes de arrancar la animación: cuando arranca, ya sabe hacia dónde va.
    onTargetValueChanged: {
        const now = targetProperty.object?.[targetProperty.name] ?? targetValue;
        opening = targetValue >= now;
        way = Math.min(1, Math.abs(targetValue - now));
    }
    Move { ms: (root.opening ? root.ms : root.back) * root.way; curve: root.opening ? Motion.steady : Motion.gather }
}
