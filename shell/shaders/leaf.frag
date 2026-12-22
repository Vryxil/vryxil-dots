#version 440
// Una hoja de la carta en acordeón: los bordes entran y salen porque cada pliegue se acerca o se aleja.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float above;        // cuánto entra el borde arriba y abajo, en píxeles
    float below;
    float lightTop;
    float lightBottom;
    float ridge;        // 1 si el doblez de arriba sale hacia fuera, -1 si se hunde, 0 si no hay
    float grain;
    float pad0;
    vec2 size;
    vec4 paper;
    vec4 edge;
};
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
void main() {
    vec2 p = qt_TexCoord0 * size;
    float v = qt_TexCoord0.y, inset = mix(above, below, v), aa = max(fwidth(p.x), 0.01);
    float in_ = min(p.x - inset, size.x - inset - p.x);
    float alpha = clamp(in_ / aa + 0.5, 0.0, 1.0);
    vec3 col = paper.rgb * mix(lightTop, lightBottom, v);
    col += ridge * 0.045 * exp(-p.y / 1.6);
    col = mix(col, edge.rgb, edge.a * clamp(1.0 - abs(in_ - aa) / aa, 0.0, 1.0));
    col += (hash(floor(p)) - 0.5) * grain * 0.02;
    fragColor = vec4(col, 1.0) * alpha * qt_Opacity;
}
