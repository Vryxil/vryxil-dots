#version 440
#extension GL_GOOGLE_include_directive : enable
// Plegado en acordeón con perspectiva real. La malla tiene un vértice por
// pliegue, así que cada panel es plano y la textura no se deforma.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(location = 1) out float along;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float folds;
    float axis;         // 0 pliegues verticales (abre a lo ancho), 1 horizontales (abre a lo alto)
    float hinge;        // 0 principio, 0.5 centro, 1 final
    float stagger;
    float camera;       // distancia de la cámara
    float strength;     // intensidad del sombreado
    vec2 size;
};
#include "fold.glsl"
void main() {
    uv = qt_MultiTexCoord0;
    float u = axis < 0.5 ? uv.x : uv.y;
    float len = axis < 0.5 ? size.x : size.y;
    float s, dir, start, span;
    if (hinge < 0.25)      { s = u;                 dir =  1.0; start = 0.0; span = len; }
    else if (hinge > 0.75) { s = 1.0 - u;           dir = -1.0; start = len; span = len; }
    else                   { s = abs(u - 0.5) * 2.0; dir = u < 0.5 ? -1.0 : 1.0; start = len * 0.5; span = len * 0.5; }
    along = s * folds;
    float w = span / folds, pos = 0.0, z = 0.0;
    for (int i = 0; i < 16; i++) {
        float part = clamp(along - float(i), 0.0, 1.0);
        if (part <= 0.0) break;
        float a = foldAngle(float(i), folds, progress, stagger);
        pos += part * cos(a) * w;
        z += (mod(float(i), 2.0) < 0.5 ? 1.0 : -1.0) * part * sin(a) * w;
    }
    vec2 p = axis < 0.5 ? vec2(start + dir * pos, uv.y * size.y) : vec2(uv.x * size.x, start + dir * pos);
    float q = camera / (camera + z);
    vec2 eye = size * 0.5;
    p = eye + (p - eye) * q;
    // Multiplicar por 1/q deja la interpolación de la textura con perspectiva correcta.
    gl_Position = (qt_Matrix * vec4(p, 0.0, 1.0)) / q;
}
