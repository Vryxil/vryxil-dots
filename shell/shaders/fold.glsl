// El plegado, común al vértice y al fragmento. Pleat.qml repite `bend` y la cadena del vértice para saber dónde acaba el papel.
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float folds;        // caras entre la bisagra y el borde; hasta 16
    float axis;         // 0 pliegues verticales (abre a lo ancho), 1 horizontales (abre a lo alto)
    float hinge;        // 0 principio, 0.5 centro, 1 final
    float stagger;
    float camera;       // distancia de la cámara
    float strength;     // intensidad del sombreado
    float head;         // franja plana antes de la bisagra, en px: la cabecera de una fila
    vec2 size;          // con los márgenes de la sombra
    vec2 rim;           // lo que hay antes de la bisagra (margen y cabecera) y después del papel, en el sentido en que se abre
};
// Ángulo de una cara: de canto (0) a plana (1). Cada una arranca un poco después que la anterior y sin tirón, como si la
// que ya se mueve se la llevara por el doblez. Cerrada del todo no ocupa nada: la hoja sale de una línea y vuelve a ella.
float bend(float i) {
    float t = clamp(progress * (1.0 + stagger) - stagger * i / folds, 0.0, 1.0);
    return 1.5708 * (1.0 - t) * (1.0 - t) * (1.0 + t);
}
