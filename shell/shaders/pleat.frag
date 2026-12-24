#version 440
#extension GL_GOOGLE_include_directive : enable
// La luz de cada cara. Entra rasante desde arriba a la izquierda, como en las hojas quietas, y no cambia de lado aunque la
// hoja se abra desde el otro: lo que cambia es hacia dónde mira el papel.
layout(location = 0) in vec2 uv;
layout(location = 1) in float along;
layout(location = 0) out vec4 fragColor;
#include "fold.glsl"
layout(binding = 1) uniform sampler2D source;
const float RAKE = 1.15;    // cuánto más rasante que de frente
void main() {
    vec4 c = texture(source, uv);
    float i = clamp(floor(along), 0.0, folds - 1.0), f = clamp(along - i, 0.0, 1.0);
    vec2 px = uv * size;
    float whole = axis < 0.5 ? size.x : size.y, paper = whole - rim.x - rim.y;
    bool mid = hinge > 0.25 && hinge < 0.75, even = mod(i, 2.0) < 0.5;
    float dir = mid ? ((axis < 0.5 ? px.x : px.y) < rim.x + paper * 0.5 ? -1.0 : 1.0) : hinge < 0.5 ? 1.0 : -1.0;
    float a = bend(i), before = i - dir, b = before < -0.5 || before > folds - 0.5 ? 0.0 : bend(before);
    if (along < 0.0) {
        if (head < 0.5) c *= cos(bend(0.0));                            // la sombra sale con el papel
    } else if (a + b > 0.004) {                                         // lo que ya está liso no paga nada
        float sa = sin(a), ca = cos(a), deep = even ? 1.0 - f : f;      // del valle (0) a la cresta (1)
        bool lit = even == (dir < 0.0);
        float light = max(0.0, ca + (lit ? RAKE : -RAKE) * sa);
        // La cara de al lado, si está muy levantada, tapa la luz: su sombra se retira hacia el valle según se tumba.
        if (lit) {
            float reach = (RAKE * sin(b) - cos(b)) / (RAKE * sa + ca);
            light *= 1.0 - 0.8 * smoothstep(0.0, 0.16, reach - deep);
        }
        float k = light < 1.0 ? 1.0 - strength * 0.48 * (1.0 - light) : 1.0 + strength * strength * strength * 0.42 * (light - 1.0);
        float shut = 1.0 - deep;
        k *= 1.0 - strength * 0.38 * sa * shut * shut;          // al fondo del valle llega menos luz
        k += strength * 0.13 * sa * exp(-f * (1.0 - f) * paper / (mid ? folds * 2.0 : folds) / 1.3) * (deep > 0.5 ? 1.0 : -0.7);
        c.rgb *= k;
        // La sombra de una hoja de canto no se amontona a los lados.
        float side = axis < 0.5 ? px.y : px.x, wide = axis < 0.5 ? size.y : size.x;
        if (side < rim.y || side > wide - rim.y) c *= ca;
    }
    fragColor = c * qt_Opacity;
}
