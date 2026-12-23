#version 440
// Molinillo de papel plisado. Cada aspa es una hoja con su esquina amplia, plegada en varillas; el borde de delante se
// riza y enseña el reverso. Recogido es un capullo de pliegues hondos; abierto, las aspas se montan unas sobre otras.
// La luz no gira con él: cada cara se ilumina según hacia dónde mira en ese instante.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float angle;        // giro, en radianes
    float open;         // 0 capullo, 1 desplegado
    float blur;         // lo que avanza durante un fotograma: a esa velocidad, los bordes se funden
    float blades;
    float ribs;         // pliegues de cada aspa
    float outer;        // radio, en píxeles
    float lift;         // altura sobre la hoja: lo lejos que cae la sombra
    float relief;       // contraste de luz y pliegues
    float grain;
    vec2 size;
    vec4 deep;          // papel junto al eje y en la punta
    vec4 high;
    vec4 other;         // punta de las aspas pares
    vec4 back;          // reverso
    vec4 edge;
    vec4 shadow;
};
const float TAU = 6.2831853;
const vec2 FALL = vec2(0.50, 0.866);            // hacia dónde caen las sombras
const vec3 LIGHT = vec3(-0.485, -0.601, 0.635);
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
float sector, wide, reach;

// Distancia hacia dentro del contorno de un aspa. `s`: ángulo por detrás de su borde de delante. A lo largo del giro
// se mide en `soft` píxeles, que es lo que se corre un borde en un fotograma; hacia fuera, en píxeles.
float inside(float s, float r, float soft) {
    float t = max(s, 0.0) / wide, x = r / reach;
    float a = s * r / soft - 0.5, c = reach * 0.05 / soft;
    float out1 = reach * pow(max(0.0, 1.0 - t * t * sqrt(t)), 0.62) - r;
    float b = out1;
    if (x < 1.0) {
        float round1 = (pow(1.0 - pow(x, 1.613), 0.4) - t) * wide * r / soft;
        b *= abs(round1) / max(length(vec2(out1, round1)), 0.0001);
    }
    return a < c && b < c ? c - length(c - vec2(a, b)) : min(a, b);
}
// Cuánto entra un punto en la silueta entera. Para la sombra en la hoja.
float outline(vec2 p) {
    float r = length(p), s = mod(angle - atan(p.y, p.x), sector);
    return max(max(inside(s - sector, r, 1.0), inside(s, r, 1.0)), max(inside(s + sector, r, 1.0), inside(s + 2.0 * sector, r, 1.0)));
}
float disc(vec2 p, float r) { return clamp(r - length(p) + 0.5, 0.0, 1.0); }

// Pone una capa por debajo de lo que ya hay.
void under(inout vec4 top, vec3 col, float cover) { top += vec4(col, 1.0) * cover * (1.0 - top.a); }

void main() {
    vec2 px = qt_TexCoord0 * size, p = px - size * 0.5;
    float r = length(p);
    reach = outer * mix(0.64, 1.0, open);
    fragColor = vec4(0.0);
    if (r > reach + lift * 1.9) return;
    sector = TAU / blades;
    wide = sector * mix(0.86, 2.35, open);
    float a = atan(p.y, p.x), s = mod(angle - a, sector), odd = mod(floor((angle - a) / sector), 2.0);
    float soft = max(1.0, min(blur, sector * 0.6) * r);
    vec2 tangent = vec2(-sin(a), cos(a));
    float speck = (hash(floor(px)) - 0.5) * grain;
    vec4 outc = vec4(0.0);

    // De arriba abajo, y se deja en cuanto el papel tapa lo demás. Primero, el botón que lo sujeta.
    float knob = outer * 0.062, press = 1.0;
    if (r < knob * 2.0) {
        vec3 col = back.rgb * (1.0 + relief * (0.04 + 0.16 * dot(p / knob, LIGHT.xy) * smoothstep(0.35, 1.0, r / knob)));
        under(outc, mix(col, deep.rgb * (1.0 - relief * 0.35), disc(p, knob * 0.34)), disc(p, knob));
        press = 1.0 - shadow.a * 0.7 * smoothstep(-knob * 0.5, knob * 0.5, knob - length(p - FALL * knob * 0.42));
    }

    // Luego las aspas: la más cercana a su borde de delante es la que más se levanta.
    vec2 q = p - FALL * reach * 0.055 * (0.35 + 0.65 * open);
    float rho = clamp(r / reach, 0.0, 1.0), rq = length(q), skew = a - atan(q.y, q.x), rate1 = ribs / (wide * max(r, 1.0)) * soft;
    float fine = 1.0 - smoothstep(0.25, 0.8, rate1), tilt = mix(0.62, 0.34, open) * fine, w = clamp(rate1 * 0.8, 0.0001, 0.25);
    float curl = reach * (0.012 + 0.125 * rho * rho) * open;
    for (int k = 0; k < 3; k++) {
        if (outc.a > 0.996) break;
        float at = s + float(k) * sector, d = inside(at, r, soft);
        float body = clamp(d + 0.5, 0.0, 1.0);
        if (body <= 0.0) continue;
        float t = clamp(at / wide, 0.0, 1.0);
        vec3 col = mix(deep.rgb, mix(high.rgb, other.rgb, abs(odd - mod(float(k), 2.0))), smoothstep(0.0, 0.9, rho));

        // Pliegues: dos caras inclinadas por varilla. Al abrirse se alisan; girando deprisa se funden.
        float f = fract(t * ribs), valley = abs(2.0 * f - 1.0);
        float face = mix(0.5, smoothstep(0.5 - w, 0.5 + w, f), clamp(min(f, 1.0 - f) / w * 0.5 + 0.5, 0.0, 1.0));
        float bank = 0.50 * open * (1.0 - t) * (1.0 - t);       // el aspa entera sube hacia su borde de delante
        float light = dot(normalize(vec3(-tangent * (bank + sin(tilt) * (face * 2.0 - 1.0)), cos(tilt))), LIGHT);
        col *= 1.0 + relief * (min(0.10, (light - 0.66) * 0.80) - fine * valley * valley * valley * mix(0.30, 0.10, open));
        col *= 1.0 - relief * 0.34 * (1.0 - smoothstep(0.05, 0.50, rho));       // hacia el eje, en sombra

        // Borde de delante: el papel se riza y se ve el reverso.
        float behind = at * r;
        if (curl > 1.0 && behind < curl * 4.0 + 10.0) {
            float over = clamp((curl - behind) / soft + 0.5, 0.0, 1.0), bend = clamp(behind / curl, 0.0, 1.0) * 2.0 - 1.0;
            float turned = dot(normalize(vec3(-tangent * bend * 0.9, 0.85)), LIGHT);
            col *= 1.0 - shadow.a * 0.50 * exp(-2.2 * max(0.0, behind - curl) / (curl * 0.9 + 3.0)) * (0.55 - 0.45 * dot(tangent, FALL));
            col = mix(col, back.rgb * (1.0 + relief * min(0.08, (turned - 0.60) * 0.62)), over);
        }
        // La sombra de la que va delante, según caiga la luz.
        float ahead = mod(skew + at - sector + TAU * 0.5, TAU) - TAU * 0.5;
        if (ahead > -0.5 * sector) col *= 1.0 - shadow.a * 0.50 * smoothstep(-reach * 0.03, reach * 0.045, inside(ahead, rq, 1.0));
        // Canto del papel.
        float cut = clamp(1.4 - abs(d - 1.0), 0.0, 1.0) / soft;
        col = mix(col, edge.rgb, edge.a * cut * (0.16 + 0.4 * max(0.0, light)));
        col += speck * mix(0.018, 0.024, dot(col, vec3(0.299, 0.587, 0.114)));
        under(outc, col * press, body);
    }

    // Donde no hay papel, la sombra en la hoja: larga y blanda, y otra corta que lo asienta.
    if (outc.a < 0.996) {
        float far = outline(p - FALL * lift), close = outline(p - FALL * lift * 0.35);
        under(outc, shadow.rgb, shadow.a * (0.62 * smoothstep(-lift * 0.9, lift * 0.9, far) + 0.30 * smoothstep(-lift * 0.3, lift * 0.3, close)));
    }
    fragColor = outc * qt_Opacity;
}
