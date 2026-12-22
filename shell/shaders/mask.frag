#version 440
// Recorta una imagen con esquinas independientes: arcos, pétalos y rectángulos.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float aspect;
    vec2 size;
    vec4 radii;
};
layout(binding = 1) uniform sampler2D source;
float box(vec2 p, vec2 b, vec4 r) {
    // El reparto entre esquinas cae entre ambas curvas: así un arco puede ocupar más de media altura.
    float top = p.x < 0.0 ? r.x : r.y, low = p.x < 0.0 ? r.w : r.z;
    float s = p.y < (top - low) * 0.5 ? -1.0 : 1.0, q = s < 0.0 ? top : low;
    vec2 d = vec2(abs(p.x) - b.x, s * p.y - b.y) + q;
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - q;
}
vec4 fit(vec4 r, vec2 b) {
    r = min(r, vec4(b.x));
    vec2 k = min(vec2(1.0), 2.0 * b.y / max(vec2(r.x + r.w, r.y + r.z), 0.001));
    return r * k.xyyx;
}
void main() {
    float a = size.x / size.y;
    vec2 s = a > aspect ? vec2(1.0, aspect / a) : vec2(a / aspect, 1.0);
    vec4 c = texture(source, (qt_TexCoord0 - 0.5) * s + 0.5);
    float m = clamp(0.5 - box((qt_TexCoord0 - 0.5) * size, size * 0.5, fit(radii, size * 0.5)), 0.0, 1.0);
    fragColor = c * m * qt_Opacity;
}
