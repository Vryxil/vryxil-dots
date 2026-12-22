#version 440
// Sierra de papel: la malla tiene un vértice por lectura, y su altura viaja ya interpolada hasta cada píxel.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 at;       // x: 0…1 a lo ancho; y: altura en píxeles sobre la base
layout(location = 1) out float ridge;   // altura de la cresta en píxeles
layout(location = 2) out float step_;   // lectura, con decimales
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 a;             // 64 lecturas, de la más antigua a la más reciente
    mat4 b;
    mat4 c;
    mat4 d;
    vec4 tint;
    vec4 crest;
    vec2 size;
    float qt_Opacity;
    float slide;        // 0 la última lectura aún no ha entrado, 1 ya está
    float amp;          // altura del 100 %
    float base;         // altura del 0 %: el papel nunca desaparece
    float soft;         // 0 papel, más de 0 sombra difuminada
    float parity;
    float relief;
    float grain;
};
float reading(int i) {
    int j = i - (i / 16) * 16, col = j / 4, row = j - col * 4;
    if (i < 16) return a[col][row];
    if (i < 32) return b[col][row];
    if (i < 48) return c[col][row];
    return d[col][row];
}
void main() {
    float n = floor(qt_MultiTexCoord0.x * 63.0 + 0.5);
    float x = (n - slide) / 62.0;
    at = vec2(x, (1.0 - qt_MultiTexCoord0.y) * size.y);
    // Sin lectura (el equipo acaba de encender, o la gráfica no se estaba mirando) no hay papel.
    float v = reading(int(n));
    ridge = v < 0.0 ? -24.0 : base + amp * v;
    step_ = n;
    gl_Position = qt_Matrix * vec4(x * size.x, qt_Vertex.y, 0.0, 1.0);
}
