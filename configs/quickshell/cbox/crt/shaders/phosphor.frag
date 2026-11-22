#version 440
// Warm-up and ghost pass for crt/CrtSurface.qml. Only active while a surface
// is warming up or decaying; settled content is drawn without this shader.
//
// level: 1 = untouched, lower pulls every colour towards `base` (dim and low
//        contrast, like a tube that has not warmed up).
// smear: horizontal smear radius in px (the afterimage of a ghost).
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 base;
    vec2 texel;
    float level;
    float smear;
};

layout(binding = 1) uniform sampler2D source;

void main() {
    vec4 c = texture(source, qt_TexCoord0);
    if (smear > 0.0) {
        vec2 d = vec2(smear * texel.x, 0.0);
        vec4 l = texture(source, qt_TexCoord0 - d);
        vec4 r = texture(source, qt_TexCoord0 + d);
        c = c * 0.5 + (l + r) * 0.25;
    }
    // `source` is premultiplied, so the colour to pull towards scales with alpha.
    vec3 rgb = mix(base.rgb * c.a, c.rgb, level);
    fragColor = vec4(rgb, c.a) * qt_Opacity;
}
