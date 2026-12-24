#version 440
#extension GL_GOOGLE_include_directive : enable
layout(location = 0) in vec2 uv;
layout(location = 1) in float along;
layout(location = 2) in float near;
layout(location = 3) in vec2 at;
layout(location = 4) in float edge;
layout(location = 5) in float dusk;
layout(location = 0) out vec4 fragColor;
#include "cloth.glsl"
layout(binding = 1) uniform sampler2D source;
float box(vec2 p, vec2 b, vec4 r) {
    float q = p.y < 0.0 ? (p.x < 0.0 ? r.x : r.y) : (p.x < 0.0 ? r.w : r.z);
    vec2 d = abs(p) - b + q;
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - q;
}
void main() {
    vec2 p = (uv - 0.5) * view, b = view * 0.5;
    vec4 r = radii * edge;
    float m = clamp(0.5 - box(p, b, r) * near, 0.0, 1.0);
    vec4 cloth = vec4(0.0);
    if (m > 0.0) {
        vec2 off = abs(at - 0.5);
        vec3 c = max(off.x, off.y) > 0.5 ? ground.rgb : texture(source, at).rgb;
        // Luz rasante desde la izquierda: las caras que la miran se aclaran y las otras caen en sombra, más honda hacia el valle.
        float j = floor(abs(along) + 0.5), f = abs(along) + 0.5 - j;
        if (j > 0.5) {
            float lean = sin(tilt(j)) * strength;
            bool away = mod(j, 2.0) > 0.5;
            float valley = away ? f : 1.0 - f;
            c *= away == (along < 0.0) ? 1.0 + lean * (0.17 - 0.36 * valley * valley) : 1.0 - lean * (0.34 + 0.40 * valley);
        }
        cloth = vec4(c, 1.0) * m;
    }
    if (m < 1.0) {                      // esquinas, y sombra sobre el fondo de antes
        float reach = min(brim * view.y, view.x / panels);
        float shade = max(0.0, 1.0 - max(0.0, box(p - vec2(0.0, reach * 0.16), b, r)) / reach);
        cloth.a += (1.0 - m) * dusk * shade * shade * shade;
    }
    fragColor = cloth * qt_Opacity;
}
