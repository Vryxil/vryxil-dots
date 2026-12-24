#version 440
#extension GL_GOOGLE_include_directive : enable
// Plegado en acordeón con perspectiva real. La malla tiene un vértice por doblez y uno más a cada lado para lo que no se
// dobla: así cada cara es plana, la textura no se deforma y la bisagra cae justo en el borde del papel.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(location = 1) out float along;   // caras desde la bisagra; menos de 0, lo que queda antes de ella
#include "fold.glsl"
void main() {
    float whole = axis < 0.5 ? size.x : size.y, paper = whole - rim.x - rim.y;
    bool mid = hinge > 0.25 && hinge < 0.75;
    float count = mid ? folds * 2.0 : folds;
    // La malla reparte los vértices por igual; aquí cada uno va a su doblez.
    float k = floor((axis < 0.5 ? qt_MultiTexCoord0.x : qt_MultiTexCoord0.y) * (count + 2.0) + 0.5);
    float at = k < 0.5 ? 0.0 : k > count + 1.5 ? whole : rim.x + (k - 1.0) / count * paper;
    float from = mid ? rim.x + paper * 0.5 : hinge < 0.5 ? rim.x : whole - rim.y;
    float dir = mid ? (at < from ? -1.0 : 1.0) : hinge < 0.5 ? 1.0 : -1.0;
    float w = paper / count, pos = 0.0, z = 0.0;
    along = (at - from) * dir / w;
    if (along < 0.0) pos = along * w;
    for (int i = 0; i < 16; i++) {
        float part = along - float(i);
        if (part <= 0.0 || float(i) >= folds) break;
        if (float(i) < folds - 1.5) part = min(part, 1.0);      // el margen de fuera sigue a la última cara
        float a = bend(float(i));
        pos += part * cos(a) * w;
        z += (mod(float(i), 2.0) < 0.5 ? 1.0 : -1.0) * part * sin(a) * w;
    }
    uv = axis < 0.5 ? vec2(at / whole, qt_MultiTexCoord0.y) : vec2(qt_MultiTexCoord0.x, at / whole);
    vec2 p = axis < 0.5 ? vec2(from + dir * pos, uv.y * size.y) : vec2(uv.x * size.x, from + dir * pos);
    // El papel se hunde al doblarse, pero no salta hacia quien mira: las crestas quedan a ras de la bisagra. El punto de vista
    // está a la altura de ella, así que no se mueve de su sitio.
    float q = camera / (camera + max(z, 0.0));
    vec2 eye = axis < 0.5 ? vec2(from, size.y * 0.5) : vec2(size.x * 0.5, from);
    p = eye + (p - eye) * q;
    // Multiplicar por 1/q deja la interpolación de la textura con perspectiva correcta.
    gl_Position = (qt_Matrix * vec4(p, 0.0, 1.0)) / q;
}
