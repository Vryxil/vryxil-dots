#version 440
// Un sobre por partes, para poder meter la carta entre ellas: anverso, interior forrado, bolsillo, solapa, sello y lacre.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float part;         // 0 anverso, 1 interior, 2 bolsillo, 3 solapa, 4 sello, 5 lacre
    float margin;       // aire alrededor, para la sombra
    float radius;
    float notch;        // cuánto baja la boca en el centro
    float face;         // solapa: 0 se ve el papel, 1 se ve el forro
    float shade;        // fuerza de las sombras
    float grain;
    vec2 size;
    vec4 paper;
    vec4 lining;
    vec4 edge;
    vec4 shadow;
};
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
// El forro es un abanico: pliegues que salen del centro de la boca.
vec3 pleats(vec2 p, float reach) {
    float a = atan(p.x, abs(p.y) + reach * 0.16) * 11.0, f = fract(a), w = clamp(fwidth(a), 0.001, 0.5);
    float side = smoothstep(0.5 - w, 0.5 + w, f) - smoothstep(1.0 - w, 1.0, f);
    vec3 col = lining.rgb * mix(1.07, 0.84, side);
    return mix(col, paper.rgb, 0.10 * smoothstep(0.0, reach, length(p)));
}
void main() {
    vec2 p = qt_TexCoord0 * size - margin, box = size - margin * 2.0;
    float aa = max(max(fwidth(p.x), fwidth(p.y)), 0.01), c = box.x * 0.5, x = p.x - c, u = abs(x) / c;
    float d = rbox(p - box * 0.5, box * 0.5, radius), body = clamp(0.5 - d / aa, 0.0, 1.0);
    vec3 col = paper.rgb;
    float alpha = body, dark = 0.0;

    if (part < 1.5) {
        float below = rbox(p - box * 0.5 - vec2(0.0, margin * 0.3), box * 0.5, radius);
        dark = 0.62 * exp(-pow(max(below + margin * 0.12, 0.0) / (margin * 0.42), 1.4) * 1.6) * shade;
        if (part < 0.5) {
            col *= 1.03 - 0.07 * p.y / box.y;
            col = mix(col, edge.rgb, edge.a * clamp(1.0 - abs(d + aa) / aa, 0.0, 1.0));
        } else {
            col = pleats(vec2(x, p.y), box.y) * (0.90 - 0.34 * smoothstep(0.0, notch * 1.6, p.y));
            col = mix(paper.rgb * 0.94, col, clamp((-d - 7.0) / aa, 0.0, 1.0));
        }
    } else if (part < 2.5) {
        float s = sqrt(u * u + 0.006), f = p.y - notch * (1.0 - s) / 0.9225;
        float apex = notch - 5.0, g = (p.y - apex - (box.y - apex) * sqrt(u * u + 0.0012)) * 0.72;
        alpha = body * clamp(f / aa + 0.5, 0.0, 1.0);
        // La solapa de abajo va encima de las laterales.
        col *= g < 0.0 ? 0.955 - 0.13 * shade * exp(g / 10.0) : 1.0 - 0.05 * p.y / box.y;
        col += clamp(1.0 - abs(g - aa) / (1.2 * aa), 0.0, 1.0) * 0.05;
        col += clamp(1.0 - abs(f - aa) / (1.2 * aa), 0.0, 1.0) * 0.06;
        dark = f < 0.0 ? step(d, 0.0) * 0.55 * shade * exp(f / 7.0) : 0.0;
    } else if (part < 3.5) {
        float f = 1.006 - sqrt(u * u + 0.012) - pow(max(p.y / box.y, 0.0), 1.32), w = max(fwidth(f), 0.0005);
        alpha = clamp(f / w + 0.5, 0.0, 1.0) * clamp(p.y / aa + 1.0, 0.0, 1.0);
        vec3 outside = paper.rgb * (1.02 - 0.05 * p.y / box.y);
        outside += clamp(1.0 - abs(f / w - 1.4) / 1.4, 0.0, 1.0) * 0.06;
        vec3 inside = mix(paper.rgb * 0.97, pleats(vec2(x, p.y), box.y), clamp((f - 0.055) / w, 0.0, 1.0));
        col = mix(outside, inside, face);
        dark = p.y < 0.0 ? 0.0 : (1.0 - face) * 0.5 * shade * exp(min(f, 0.0) * 26.0);
    } else if (part < 4.5) {
        vec2 n = max(round(box / 6.6), 1.0), pitch = box / n, near = (floor(p / pitch) + 0.5) * pitch;
        float hole = min(length(vec2(p.x - near.x, min(abs(p.y), abs(box.y - p.y)))), length(vec2(min(abs(p.x), abs(box.x - p.x)), p.y - near.y)));
        alpha = body * clamp((hole - 1.75) / aa + 0.5, 0.0, 1.0);
        dark = 0.35 * shade * exp(-max(rbox(p - box * 0.5 - vec2(0.0, 1.5), box * 0.5, 2.0), 0.0) / 2.5);
    } else {
        vec2 q = p - box * 0.5;
        float a = atan(q.y, q.x), R = c * (0.93 + 0.045 * sin(a * 3.0 + 0.8) + 0.03 * sin(a * 5.0 - 1.2)), r = length(q), t = r / R;
        alpha = clamp((R - r) / aa + 0.5, 0.0, 1.0);
        // Canto redondeado y un hundido en el centro, donde aprieta el sello.
        float slope = smoothstep(0.78, 1.0, t) * 1.2 - smoothstep(0.60, 0.68, t) * (1.0 - smoothstep(0.68, 0.76, t)) * 0.9;
        float lit = dot(normalize(vec3(q / max(r, 0.01) * slope, 1.0)), normalize(vec3(-0.45, -0.62, 0.72)));
        col = lining.rgb * (0.52 + 0.62 * lit) + pow(max(lit, 0.0), 24.0) * 0.16;
        dark = 0.5 * shade * exp(-max(length(q - vec2(0.0, 2.0)) - R, 0.0) / 3.5);
    }
    col += (hash(floor(p)) - 0.5) * grain * 0.022;
    float under = clamp(dark, 0.0, 1.0) * shadow.a * (1.0 - alpha);
    fragColor = vec4(col * alpha + shadow.rgb * under, alpha + under) * qt_Opacity;
}
