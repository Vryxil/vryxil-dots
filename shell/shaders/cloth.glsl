// El gesto de cambiar de fondo, común al vértice y al fragmento. `s` va del centro (0) al borde (1) y `t` es el tiempo.
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;            // 0: la hoja de la galería, plana; 1: el fondo de pantalla, plano
    float panels;       // caras entre pliegues; impar, para que la del centro mire siempre de frente
    float brim;         // margen de arriba y de abajo para la sombra, en alturas de pantalla
    vec2 view;          // tamaño de la pantalla
    vec4 rest;          // dónde está la hoja al empezar: x, y, ancho, alto
    vec4 radii;         // sus esquinas
    vec4 cropFrom;      // encuadre de la imagen en la hoja: escala (xy) y desplazamiento (zw)
    vec4 cropTo;        // y en el fondo
    vec4 ground;        // lo que rodea a la imagen si no llena la pantalla
    float strength;
};
// Primero coge aire: todos los pliegues se marcan a la vez, y desde el primer fotograma.
float breath() { float x = 1.0 - clamp(t / 0.2, 0.0, 1.0); return 1.0 - x * x; }
// Después se abre en ola, del centro a los bordes: arranca suave y llega muy asentada.
float opened(float s) {
    float x = clamp((t - 0.06 - 0.27 * s) / 0.67, 0.0, 1.0);
    x = x * x * (3.0 - 2.0 * x);
    return 1.0 - pow(1.0 - x, 2.3);
}
float tilt(float j) { return 0.92 * breath() * (1.0 - opened(min(1.0, j * 2.0 / panels))); }
