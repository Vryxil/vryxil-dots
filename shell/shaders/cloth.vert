#version 440
#extension GL_GOOGLE_include_directive : enable
// La hoja elegida en la galería se despliega hasta ser el fondo de pantalla. La tela tiene desde el principio el tamaño de la
// pantalla, pero empieza lejos: acercarla, en vez de estirarla, conserva la perspectiva de cada cara y no deforma la imagen.
// La malla tiene un vértice por pliegue y una columna más a cada lado, para la sombra.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(location = 1) out float along;   // caras desde el centro, con signo
layout(location = 2) out float near;    // escala: píxeles de pantalla por píxel de tela
layout(location = 3) out vec2 at;       // punto de la imagen
// Iguales en toda la tela: se calculan aquí para no repetirlos en cada píxel.
layout(location = 4) out float edge;    // cuánto les queda por abrirse a los bordes
layout(location = 5) out float dusk;    // fuerza de la sombra
#include "cloth.glsl"
void main() {
    float col = qt_MultiTexCoord0.x * (panels + 2.0) - 1.0 - panels * 0.5;
    float side = col < 0.0 ? -1.0 : 1.0, s = min(abs(col), panels * 0.5), w = view.x / panels;
    float x = min(s, 0.5) * w + (abs(col) - s) * w, z = 0.0;
    for (int i = 1; i < 12; i++) {
        float part = clamp(s - float(i) + 0.5, 0.0, 1.0);
        if (part <= 0.0) break;
        float a = tilt(float(i));
        x += part * cos(a) * w;
        z += (mod(float(i), 2.0) > 0.5 ? 1.0 : -1.0) * part * sin(a) * w;
    }
    float o = opened(s * 2.0 / panels), camera = view.x * 1.6, far = rest.z / view.x;
    float q = camera / (camera + z + camera * (1.0 / far - 1.0) * (1.0 - o));
    uv = vec2(col / panels + 0.5, mix(-brim, 1.0 + brim, qt_MultiTexCoord0.y));
    // El viaje hasta el centro de la pantalla, y el alto que falte si no tiene la forma de la hoja, son de la tela entera:
    // si cada cara fuera a su ritmo, en un monitor vertical acabaría en punta.
    float way = opened(0.5);
    vec2 p = mix(rest.xy + rest.zw * 0.5, view * 0.5, way) + vec2(side * x, (uv.y - 0.5) * view.y * mix(rest.w / (view.y * far), 1.0, way)) * q;
    along = col;
    vec4 crop = mix(cropFrom, cropTo, way);
    at = (uv - 0.5) * crop.xy + 0.5 + crop.zw;
    edge = 1.0 - opened(1.0);
    dusk = 0.5 * breath();
    near = q;
    gl_Position = (qt_Matrix * vec4(p, 0.0, 1.0)) / q;
}
