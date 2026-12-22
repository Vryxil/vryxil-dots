#version 440
// Farolillo de papel plisado, visto un poco desde abajo. Es una superficie de revolución: cada píxel busca a qué
// altura del farol corresponde y de ahí salen el pliegue, la luz de dentro y la boca por la que asoma.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float kind;         // silueta: 0 globo, 1 columna, 2 pera, 3 disco, 4 doble
    float body;         // alto del papel, en píxeles
    float head;         // dónde empieza
    float radius;
    float open;         // 0 recogido, 1 desplegado del todo
    float glow;         // luz de dentro
    float ribs;
    float grain;
    float shade;        // fuerza de la sombra en la pared
    float relief;       // contraste de los pliegues
    float pad0;
    vec2 size;
    vec4 paper;
    vec4 lit;
    vec4 edge;
    vec4 shadow;
};
const float K = 0.15;       // cuánto se ve desde abajo
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
float outline(float t) {
    float s = sin(3.14159265 * t), r;
    if (kind < 0.5)      { float c = 1.84 * t - 0.92; r = sqrt(max(0.0, 1.0 - c * c)); }
    else if (kind < 1.5) r = 0.46 + 0.28 * pow(max(s, 0.0), 0.28);
    else if (kind < 2.5) r = 0.36 + 0.64 * pow(max(sin(3.14159265 * pow(t, 1.75)), 0.0), 0.85);
    else if (kind < 3.5) r = 0.42 + 0.66 * pow(max(s, 0.0), 0.8);
    else                 r = 0.40 + 0.46 * pow(abs(sin(6.2831853 * t)), 0.75) * (t < 0.5 ? 0.86 : 1.06);
    // Recogido no tiene forma: es un montón de aros.
    return mix(0.74, r, smoothstep(0.02, 0.42, open));
}
float away(vec2 p, float h) {
    float r = radius * outline(clamp(p.y / h, 0.0, 1.0));
    return length(max(vec2(abs(p.x) - r, max(-p.y, p.y - h)), 0.0));
}
void main() {
    vec2 p = vec2(qt_TexCoord0.x * size.x - size.x * 0.5, qt_TexCoord0.y * size.y - head);
    float h = max(body, 1.0), px = max(fwidth(p.x), 0.01), r1 = radius * outline(1.0);

    // Fuera del papel no hay nada que buscar: es la mayor parte del recuadro y así sale casi gratis.
    vec3 col = vec3(0.0);
    float solid = 0.0;
    if (abs(p.x) < radius * 1.1 && p.y > -K * radius * 1.1 - 2.0 && p.y < h + K * radius * 1.1 + 2.0) {
        float t = p.y / h, r = radius, s = 0.0;
        for (int i = 0; i < 6; i++) {
            r = radius * outline(clamp(t, 0.0, 1.0));
            s = sqrt(max(0.0, 1.0 - (p.x * p.x) / (r * r)));
            t = (p.y + K * r * s) / h;
        }
        float along = clamp(t, 0.0, 0.9999) * ribs, f = fract(along);
        float crest = 1.0 - abs(2.0 * f - 1.0);                 // 0 en el aro, 1 en mitad del papel
        float rim = r * (1.0 - (1.0 - crest) * mix(0.075, 0.018, open));
        float inside = clamp((rim - abs(p.x)) / px + 0.5, 0.0, 1.0);
        float side = p.x / max(r, 1.0);

        // Papel por fuera.
        float tilt = mix(1.2, 0.42, open) * (f < 0.5 ? -1.0 : 1.0);
        vec3 n = vec3(side * cos(tilt), sin(tilt), s * cos(tilt));
        float light = dot(n, normalize(vec3(-0.42, -0.62, 0.66)));
        // Muy recogido, los pliegues son más finos que un píxel: se funden para que no bailen.
        float fine = smoothstep(1.4, 5.0, h / ribs / px);
        col = paper.rgb * (1.0 + relief * mix(0.10 * s - 0.24 + 0.10 * (-side), 0.50 * light - 0.36, fine));
        // Luz de dentro: más viva donde el papel mira de frente y cerca de la llama.
        float flame = exp(-pow((t - 0.56) / 0.46, 2.0));
        float through = glow * (0.30 + 0.70 * pow(s, 0.75)) * (0.55 + 0.45 * flame) * (0.86 + 0.14 * crest);
        col = mix(col, lit.rgb * (0.90 + 0.16 * crest), clamp(through, 0.0, 1.0));
        col += lit.rgb * glow * 0.22 * pow(s, 2.5) * flame * (0.6 + 0.4 * crest);
        float wire = exp(-min(f, 1.0 - f) / ribs * h / 1.15);
        col *= 1.0 - (0.30 - 0.12 * open) * wire * fine * relief;
        col = mix(col, edge.rgb, 0.35 * clamp(1.0 - abs(rim - abs(p.x) - px) / (1.4 * px), 0.0, 1.0) * edge.a);
        float lo = clamp(t * h / px + 0.5, 0.0, 1.0), hi = clamp((1.0 - t) * h / px + 0.5, 0.0, 1.0);
        float cover = inside * lo * hi;

        // Boca: por abajo se ve el interior encendido.
        float u = p.x / r1, m = sqrt(max(0.0, 1.0 - u * u));
        float mouth = clamp((r1 - abs(p.x)) / px + 0.5, 0.0, 1.0) * clamp((h + K * r1 * m - p.y) / px + 0.5, 0.0, 1.0) * clamp((p.y - (h - K * r1 * m)) / px + 0.5, 0.0, 1.0);
        vec3 deep = mix(paper.rgb * (1.0 - 0.58 * relief), lit.rgb * 1.12, glow * (0.55 + 0.45 * m)) * (0.86 + 0.14 * clamp((p.y - h) / (K * r1) + 1.0, 0.0, 2.0) * 0.5);
        float lip = clamp(1.0 - abs(p.y - (h + K * r1 * m)) / (1.3 * px), 0.0, 1.0);
        deep = mix(deep, edge.rgb, lip * 0.55 * edge.a);
        col = mix(deep, col, cover);
        solid = max(cover, mouth);
        col += (hash(floor(p)) - 0.5) * grain * 0.02;
    }

    // En la pared: la sombra del farol y, alrededor, su luz.
    vec4 wall = vec4(0.0);
    if (solid < 1.0) {
        float gap = away(p, h);
        float dark = smoothstep(34.0, -6.0, away(p - vec2(15.0, 24.0), h + K * r1)) * shade * shadow.a;
        float halo = glow * (0.62 * exp(-gap / 24.0) + 0.30 * exp(-gap / 60.0));
        vec2 fade = smoothstep(vec2(0.0), vec2(74.0), min(qt_TexCoord0 * size, size - qt_TexCoord0 * size));
        halo *= fade.x * fade.y * lit.a;
        wall = vec4(shadow.rgb * dark, dark) * (1.0 - halo * 0.6) + vec4(lit.rgb * halo * 0.42, halo * 0.30);
    }
    fragColor = (vec4(col, 1.0) * solid + wall * (1.0 - solid)) * qt_Opacity;
}
