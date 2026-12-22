#version 440
layout(location = 0) in vec2 uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float camera;
    float aspect;
    float shade;
    vec2 from;
    vec2 to;
    vec2 view;
    vec2 eye;
    vec2 face;
    float roof;
    float dim;
    vec4 radii;
    vec4 fog;
    vec2 pan;
    float ready;
    float gloss;
};
layout(binding = 1) uniform sampler2D source;
float box(vec2 p, vec2 b, vec4 r) {
    float q = p.y < 0.0 ? (p.x < 0.0 ? r.x : r.y) : (p.x < 0.0 ? r.w : r.z);
    vec2 d = abs(p) - b + q;
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - q;
}
void main() {
    // Recorte tipo «cover»: la cara muestra una franja centrada de la imagen.
    float a = face.x / face.y;
    vec2 s = a > aspect ? vec2(1.0, aspect / a) : vec2(a / aspect, 1.0);
    vec2 t = (uv - 0.5) * s * 0.965 + 0.5 + pan * (1.0 - s * 0.965) * 0.5;
    vec3 c = mix(fog.rgb, texture(source, t).rgb, ready);
    c *= mix(1.0, 0.80 + 0.40 * uv.x, gloss) * shade;
    c = mix(c, fog.rgb, dim);
    float d = box((uv - 0.5) * face, face * 0.5, radii);
    float m = clamp(0.5 - d, 0.0, 1.0);
    fragColor = vec4(c, 1.0) * m * qt_Opacity;
}
