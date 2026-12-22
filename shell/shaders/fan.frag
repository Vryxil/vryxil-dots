#version 440
// Abanico plisado: media vuelta de varillas. Cada una son dos caras inclinadas y su luz
// depende de hacia dónde miran, como en un abanico de verdad. Las ya sonadas se tiñen.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float open;         // 0 cerrado, 1 media vuelta completa
    float progress;     // 0..1, varillas teñidas
    float ribs;
    float slack;        // 0 tenso, 1 recogido: pliegues más hondos
    float inner;        // radios en píxeles
    float outer;
    float touch;        // varilla bajo el cursor; negativo si no hay
    float grain;
    float strength;     // intensidad del sombreado
    float foot;         // píxeles por debajo del diámetro
    vec2 size;
    vec4 on;
    vec4 off;
    vec4 shadow;
};
const float PI = 3.14159265;
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
void main() {
    vec2 px = qt_TexCoord0 * size;
    vec2 p = vec2(px.x - size.x * 0.5, size.y - foot - px.y);     // origen en el eje, y hacia arriba
    float r = length(p), a = atan(p.y, -p.x);                     // 0 a la izquierda, PI a la derecha
    float span = max(open, 0.0001) * PI;
    float along = clamp(a / span, 0.0, 0.99999) * ribs;
    float i = floor(along), f = along - i;
    float ridge = 1.0 - abs(2.0 * f - 1.0);                       // 0 en el valle, 1 en la cresta

    float depth = clamp(max(slack, 1.0 - open), 0.0, 1.0);
    float near = touch < 0.0 ? 0.0 : clamp(1.0 - abs(i + 0.5 - touch) / 2.6, 0.0, 1.0);
    float tip = outer - (1.0 - ridge) * mix(5.0, 9.0, depth) + near * near * 9.0;

    // Normal de cada cara: se inclina a un lado u otro de la varilla.
    float tilt = mix(0.42, 1.05, depth);
    vec2 tangent = vec2(sin(a), cos(a));
    float w = clamp(ribs / (span * max(r, 1.0)) * 0.75, 0.0001, 0.25);
    float face = smoothstep(0.5 - w, 0.5 + w, f);
    face = mix(0.5, face, clamp(min(f, 1.0 - f) / w * 0.5 + 0.5, 0.0, 1.0));
    vec3 n = normalize(vec3(tangent * sin(tilt) * (face * 2.0 - 1.0), cos(tilt)));
    float light = dot(n, normalize(vec3(-0.50, 0.62, 0.60)));
    float valley = pow(1.0 - ridge, 3.0) * mix(0.16, 0.42, depth);

    float played = clamp((progress * ribs - along) / max(w, 0.02) + 0.5, 0.0, 1.0) * step(0.0001, progress);
    vec3 col = mix(off.rgb, on.rgb, played);
    float lum = dot(col, vec3(0.299, 0.587, 0.114));
    col *= 1.0 + strength * ((light - 0.62) * 0.95 - valley);
    // El canto exterior coge luz; hacia el eje, el papel cae en sombra.
    col *= 1.0 - strength * 0.22 * (1.0 - smoothstep(inner, inner + (outer - inner) * 0.55, r));
    col += clamp(1.0 - abs(r - tip + 1.2), 0.0, 1.0) * mix(0.07, 0.03, lum) * (0.4 + 0.6 * max(p.y / outer, 0.0));
    col += (hash(floor(px)) - 0.5) * grain * mix(0.018, 0.024, lum);

    float edge = a >= 0.0 ? r * (span - a) : -100.0;
    float side = clamp(0.5 + p.y, 0.0, 1.0) * clamp(0.5 + edge, 0.0, 1.0);
    float body = clamp(0.5 - (r - tip), 0.0, 1.0) * clamp(0.5 + (r - inner), 0.0, 1.0) * side;

    float fall = clamp(1.0 - (r - outer + 4.0) / 26.0, 0.0, 1.0) * step(inner, r);
    float sh = shadow.a * fall * fall * 0.55 * clamp(0.5 + p.y / 18.0, 0.0, 1.0) * clamp(0.5 + edge / 14.0, 0.0, 1.0);
    fragColor = (vec4(col, 1.0) * body + vec4(shadow.rgb * sh, sh) * (1.0 - body)) * qt_Opacity;
}
