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
    float q = p.y < 0.0 ? (p.x < 0.0 ? r.x : r.y) : (p.x < 0.0 ? r.w : r.z);
    vec2 d = abs(p) - b + q;
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - q;
}
void main() {
    float a = size.x / size.y;
    vec2 s = a > aspect ? vec2(1.0, aspect / a) : vec2(a / aspect, 1.0);
    vec4 c = texture(source, (qt_TexCoord0 - 0.5) * s + 0.5);
    float m = clamp(0.5 - box((qt_TexCoord0 - 0.5) * size, size * 0.5, min(radii, vec4(min(size.x, size.y) * 0.5))), 0.0, 1.0);
    fragColor = c * m * qt_Opacity;
}
