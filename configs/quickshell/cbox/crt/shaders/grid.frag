#version 440
// Faint scanline and aperture-grille overlay for crt/CrtGrid.qml. Draws only
// black with alpha, so it never recolours the content underneath.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float pitch;
    float scanline;
    float grille;
};

void main() {
    vec2 p = floor(qt_TexCoord0 * size);
    // Last row of every scanline period is the dark one.
    float scan = mod(p.y, pitch) >= pitch - 1.0 ? scanline : 0.0;
    // One pixel column in three is the dark stripe between phosphor triads.
    float stripe = mod(p.x, 3.0) >= 2.0 ? grille : 0.0;
    float a = clamp(scan + stripe, 0.0, 1.0);
    fragColor = vec4(0.0, 0.0, 0.0, a) * qt_Opacity;
}
