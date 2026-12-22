#version 440
// Una cara del leporello de la galería: un plano entre dos bisagras situadas
// en el espacio (x, z), visto por una cámara común a todas las caras.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float camera;
    float aspect;       // ancho / alto de la imagen
    float shade;        // luz de la cara: <1 en sombra
    vec2 from;          // bisagra izquierda (x, z)
    vec2 to;            // bisagra derecha (x, z)
    vec2 view;          // tamaño de la ventana
    vec2 eye;           // punto de fuga
    vec2 face;          // ancho y alto reales de la cara
    float roof;          // y superior
    float dim;          // cuánto se funde con el escenario
    vec4 radii;
    vec4 fog;
    vec2 pan;           // desplazamiento del encuadre (parallax)
    float ready;
    float gloss;
};
void main() {
    uv = qt_MultiTexCoord0;
    vec2 xz = mix(from, to, uv.x);
    float y = roof + uv.y * face.y;
    float q = camera / (camera + xz.y);
    vec2 p = eye + (vec2(xz.x, y) - eye) * q;
    gl_Position = (qt_Matrix * vec4(p, 0.0, 1.0)) / q;
}
