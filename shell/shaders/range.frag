#version 440
layout(location = 0) in vec2 at;
layout(location = 1) in float ridge;
layout(location = 2) in float step_;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    mat4 a;
    mat4 b;
    mat4 c;
    mat4 d;
    vec4 tint;
    vec4 crest;
    vec2 size;
    float qt_Opacity;
    float slide;
    float amp;
    float base;
    float soft;
    float parity;
    float relief;
    float grain;
};
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
void main() {
    float wide = size.x / 62.0;
    // Dentro de un tramo la cresta es recta: su pendiente es la misma en todo él.
    float ds = dFdx(step_);
    float slope = abs(ds) > 1e-6 ? dFdx(ridge) / (ds * wide) : 0.0;
    float d = (ridge - at.y) / sqrt(1.0 + slope * slope);
    float ends = min(at.x, 1.0 - at.x) * size.x;
    if (soft > 0.0) {
        float s = smoothstep(-soft, soft * 0.7, d) * smoothstep(-soft, soft, ends) * (1.0 - 0.75 * at.y / size.y);
        fragColor = vec4(tint.rgb, 1.0) * tint.a * s * qt_Opacity;
        return;
    }
    float px = max(fwidth(at.y), 0.001), side = max(fwidth(at.x) * size.x, 0.001);
    float body = clamp(d / px + 0.5, 0.0, 1.0) * clamp(ends / side + 0.5, 0.0, 1.0);
    // Cada tramo es una cara del pliegue: una mira a la luz y la siguiente le da la espalda.
    float i = floor(step_), f = step_ - i;
    bool away = mod(i + parity, 2.0) < 0.5;
    float fold = away ? -(0.10 + 0.16 * f) : 0.07 - 0.13 * (1.0 - f);
    float lean = clamp(slope * 0.55, -1.0, 1.0);        // la ladera que sube hacia la derecha recibe la luz
    vec3 col = tint.rgb * (1.0 + relief * (fold + lean * 0.16));
    // Al pie se junta la sombra; arriba, el canto del papel brilla.
    col *= 1.0 - relief * 0.30 * (1.0 - smoothstep(0.0, 26.0, at.y));
    float edge = clamp(1.0 - abs(d / px - 1.2) * 0.62, 0.0, 1.0);
    col = mix(col, crest.rgb, edge * crest.a);
    col += (hash(floor(vec2(at.x * size.x, at.y))) - 0.5) * grain * 0.02;
    fragColor = vec4(col, 1.0) * body * tint.a * qt_Opacity;
}
