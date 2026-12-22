#version 440
#extension GL_GOOGLE_include_directive : enable
layout(location = 0) in vec2 uv;
layout(location = 1) in float along;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float progress;
    float folds;
    float axis;
    float hinge;
    float stagger;
    float camera;
    float strength;
    vec2 size;
};
layout(binding = 1) uniform sampler2D source;
#include "fold.glsl"
void main() {
    vec4 c = texture(source, uv);
    float i = min(floor(along), folds - 1.0), f = along - i;
    float s = sin(foldAngle(i, folds, progress, stagger));
    bool away = mod(i, 2.0) < 0.5;
    // Las caras que miran a la luz se aclaran; las otras caen en sombra, más honda hacia el valle.
    float valley = away ? f : 1.0 - f;
    float k = away ? 1.0 - strength * s * (0.42 + 0.46 * valley) : 1.0 + strength * s * (0.10 - 0.34 * valley);
    fragColor = vec4(c.rgb * k, c.a) * qt_Opacity;
}
