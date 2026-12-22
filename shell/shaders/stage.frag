#version 440
// Escenario de la galería: pared mate, suelo apenas distinto y la sombra del
// leporello. Un único plano opaco, sin texturas.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float floorY;       // horizonte, en px
    float grain;
    float reach;        // semiancho del leporello abierto, en px
    vec2 size;
    vec2 lamp;          // punto de luz, en fracción de pantalla
    vec4 tint;
};
float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
void main() {
    vec2 px = qt_TexCoord0 * size;
    float lum = dot(tint.rgb, vec3(0.299, 0.587, 0.114));
    vec2 l = (qt_TexCoord0 - lamp) * vec2(size.x / size.y, 1.0);
    float glow = exp(-dot(l, l) * 1.5);
    vec3 wall = tint.rgb * (1.0 + (glow - 0.45) * mix(0.62, 0.09, lum));
    float deep = clamp((px.y - floorY) / (size.y - floorY), 0.0, 1.0);
    vec3 ground = tint.rgb * mix(mix(1.30, 0.965, lum), mix(0.86, 1.0, lum), deep);
    vec3 col = mix(wall, ground, smoothstep(-34.0, 34.0, px.y - floorY));
    // Sombra de la hoja sobre el suelo.
    vec2 s = vec2((px.x - size.x * 0.5) / max(reach, 1.0), (px.y - floorY - 6.0) / (px.y > floorY + 6.0 ? 62.0 : 22.0));
    float sh = exp(-dot(s, s) * 1.6) * (1.0 - smoothstep(0.86, 1.12, abs(s.x)));
    col *= 1.0 - sh * mix(0.62, 0.17, lum);
    col += (hash(floor(px)) - 0.5) * (0.006 + 0.014 * grain);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
