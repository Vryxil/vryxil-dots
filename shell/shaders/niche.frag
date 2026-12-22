#version 440
// Nicho de papel: arcos anidados en perspectiva, tallados en la hoja. Los primeros `raised` se levantan y se tiñen,
// cada uno un poco más hacia quien mira que el anterior. No recorre los arcos: al ser un cono visto de frente, de cada píxel
// se despeja directamente a qué arco pertenece, y con dos lecturas más sale la sombra.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float rings;        // cuántos arcos hay
    float grown;        // cuántos se ven ya: al abrir nacen uno tras otro
    float raised;       // cuántos se han levantado; el último puede ir a medias
    float lit;          // elegido
    vec2 size;
    vec2 center;        // centro del arco más hondo
    vec2 drift;         // cuánto se corre el centro de un arco al siguiente: el punto de fuga
    vec2 foot;          // suelo del más hondo, y lo que baja cada uno
    float door;         // radio del más hondo
    float pitch;        // lo que crece cada uno
    float relief;       // contraste de luz y pliegues
    float grain;
    vec4 deep;
    vec4 high;
    vec4 hollow;
    vec4 plain;
    vec4 edge;
    vec4 shadow;
};
const vec2 FALL = vec2(0.50, 0.866);            // hacia dónde caen las sombras
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
// Arco al que pertenece un punto, con decimales: el entero es el borde de dentro.
float level(vec2 p) {
    vec2 q = p - center;
    float leg = max((q.x - door) / (pitch + drift.x), (-q.x - door) / (pitch - drift.x));
    float k = leg;
    if (q.y < leg * drift.y) {
        float a = dot(drift, drift) - pitch * pitch, b = -(dot(q, drift) + door * pitch), c = dot(q, q) - door * door;
        k = c / (sqrt(max(0.0, b * b - a * c)) - b);
    }
    return max(k, (p.y - foot.x) / foot.y);
}
float lift(float ring) { float t = clamp(raised - ring, 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }

// Papel de un arco: el de la hoja si está plegado, teñido si se ha levantado.
vec3 strip(float ring) {
    float t = (ring + 1.0) / rings;
    return mix(plain.rgb * (1.0 + relief * (0.10 * t - 0.07)), mix(deep.rgb, high.rgb, t), lift(ring));
}
// Al fondo, el hueco: un poco de luz en el suelo y la sombra del primer arco.
vec3 depth(vec2 p) {
    float s = level(p - FALL * (7.0 + 0.6 * raised));
    return hollow.rgb * (1.0 + (0.25 + 0.55 * lit) * smoothstep(foot.x - 110.0, foot.x, p.y)) * (1.0 - 0.6 * smoothstep(-0.9, 0.6, s) * shadow.a);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float k = level(p), w = max(fwidth(k), 0.0001), px = max(fwidth(p.y), 0.01);
    float up = ceil(raised - 0.001);
    vec4 outc = vec4(0.0);

    // En la hoja, alrededor, la sombra: la del nicho apenas; la de lo levantado crece con ello.
    if (k > grown - 0.5) {
        float far = 3.0 + 1.3 * raised, soft = far / pitch;
        float dark = (1.0 - smoothstep(grown - soft, grown + soft, level(p - FALL * far))) * (0.25 + 0.05 * raised) * shadow.a;
        outc = vec4(shadow.rgb * dark, dark);
    }
    if (k < grown + w) {
        float ring = floor(clamp(k, -1.0, rings - 0.001));
        vec2 q = p - center - max(k, 0.0) * drift;
        bool arch = q.y < 0.0, tread = (p.y - foot.x) / foot.y > k - 0.0005;
        float away = max(length(q), 0.001);
        vec2 n = tread ? vec2(0.0, 1.0) : arch ? q / away : vec2(sign(q.x), 0.0);     // hacia fuera
        float face = dot(n, FALL);                              // la cara de abajo a la derecha mira a la luz
        vec3 col = ring < 0.0 ? depth(p) : strip(ring);
        if (ring >= 0.0) {
            float h = lift(ring), inner = (k - ring) / w;
            // El borde con el arco anterior, suavizado.
            if (inner < 1.0) col = mix(ring < 0.5 ? depth(p) : strip(ring - 1.0), col, inner);
            col *= 1.0 + relief * (tread ? 0.10 : 0.12 * face - 0.02) * (0.6 + 0.4 * h);
            // Sobre la puerta, un abanico: los pliegues del elegido se abren.
            if (arch && !tread) {
                float f = fract(atan(q.x, -q.y) / 3.14159265 * 13.0), fine = smoothstep(2.0, 6.0, away * 0.2417 / px);
                float fold = smoothstep(0.0, 0.10, f) - smoothstep(0.46, 0.56, f);
                float ends = smoothstep(0.0, 14.0, -q.y);
                col *= 1.0 + relief * fine * ends * (0.012 + 0.062 * lit) * h * (fold * 2.0 - 1.0);
            }
            // La sombra del siguiente, que está más cerca.
            if (ring + 1.0 < rings) {
                float tall = 0.40 + 0.60 * lift(ring + 1.0);
                float s = level(p - FALL * 5.5 * tall) - ring - 1.0;
                col *= 1.0 - shadow.a * tall * (0.44 * smoothstep(-0.12, 0.34, s) + 0.16 * smoothstep(0.35, 1.0, k - ring));
            }
            // Canto del papel.
            float cut = clamp(1.3 - abs(inner - 0.8), 0.0, 1.0) * (0.18 + 0.42 * max(0.0, face)) * (0.5 + 0.5 * h);
            if (ring + 1.0 == up) cut += clamp(1.3 - abs((ring + 1.0 - k) / w - 0.4), 0.0, 1.0) * h * (0.30 - 0.30 * min(face, 0.0));
            col = mix(col, edge.rgb, edge.a * min(cut, 1.0));
        }
        col += (hash(floor(p / px)) - 0.5) * grain * 0.02;
        float a = clamp((grown - k) / w + 0.5, 0.0, 1.0);
        outc = vec4(col, 1.0) * a + outc * (1.0 - a);
    }
    fragColor = outc * qt_Opacity;
}
