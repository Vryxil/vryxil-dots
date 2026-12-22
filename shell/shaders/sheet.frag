#version 440
// Hoja: la superficie de Plissé. Papel mate con canto iluminado, grano y dos
// sombras (contacto y ambiente), todo en una sola pasada y sin texturas.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float margin;       // espacio reservado alrededor para la sombra
    float elevation;    // 0 apoyada, 1 flotando
    float grain;
    vec2 size;          // tamaño total, sombra incluida
    vec2 pad0;
    vec4 radii;         // sup. izq., sup. der., inf. der., inf. izq.
    vec4 tint;
    vec4 line;
    vec4 shadow;
};

float box(vec2 p, vec2 b, vec4 r) {
    float q = p.y < 0.0 ? (p.x < 0.0 ? r.x : r.y) : (p.x < 0.0 ? r.w : r.z);
    vec2 d = abs(p) - b + q;
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - q;
}
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
void main() {
    vec2 px = qt_TexCoord0 * size;
    vec2 p = px - size * 0.5;
    vec2 b = size * 0.5 - margin;
    vec4 r = min(radii, vec4(min(b.x, b.y)));
    float d = box(p, b, r);
    float body = clamp(0.5 - d, 0.0, 1.0);

    // Sombra ambiente, ancha y caída; sombra de contacto, corta y pegada al canto.
    float reach = max(margin * 0.92, 1.0);
    float a = box(p - vec2(0.0, reach * 0.30 * elevation), b - 2.0, r);
    float amb = clamp(1.0 - (a + reach * 0.35) / (reach * 1.05), 0.0, 1.0);
    amb = amb * amb * (3.0 - 2.0 * amb);
    float c = clamp(1.0 - (box(p - vec2(0.0, 1.5), b, r) + 1.0) / 5.0, 0.0, 1.0);
    float sh = shadow.a * clamp(amb * amb * 0.80 * elevation + c * c * 0.30, 0.0, 1.0) * step(0.5, margin);

    // Luz rasante desde arriba a la izquierda: apenas un cambio de tono a lo largo de la hoja.
    vec3 col = tint.rgb;
    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    col *= 1.0 + (0.5 - px.y / size.y) * mix(0.10, 0.018, lum);
    // Canto: más claro donde da la luz, línea de papel en el resto.
    float edge = clamp(1.0 - abs(d + 0.9), 0.0, 1.0);
    float up = clamp(-p.y / max(b.y, 1.0), 0.0, 1.0);
    col = mix(col, line.rgb, edge * line.a * (1.0 - 0.55 * up));
    col += edge * up * up * mix(0.055, 0.03, lum);
    col += (hash(floor(px)) - 0.5) * grain * mix(0.018, 0.022, lum);

    vec4 under = vec4(shadow.rgb * sh, sh);
    fragColor = (vec4(col, 1.0) * body * tint.a + under * (1.0 - body * tint.a)) * qt_Opacity;
}
