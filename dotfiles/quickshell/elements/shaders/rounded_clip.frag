#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;
    vec2 uvScale;
    float radius;
    float brightness;
    float contrast;
};

layout(binding = 1) uniform sampler2D source;

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
    vec2 halfSize = itemSize * 0.5;
    vec2 p = (qt_TexCoord0 - 0.5) * itemSize;
    float r = clamp(radius, 0.0, min(halfSize.x, halfSize.y));
    float d = sdRoundedBox(p, halfSize, r);
    float mask = 1.0 - smoothstep(-0.5, 0.5, d);

    vec2 uv = (qt_TexCoord0 - 0.5) * uvScale + 0.5;
    vec4 tex = texture(source, uv);

    // Apply brightness and contrast in straight alpha space when active.
    if (abs(brightness) > 0.001 || abs(contrast) > 0.001) {
        vec3 rgb = (tex.a > 0.0001) ? (tex.rgb / tex.a) : vec3(0.0);
        rgb = (rgb - 0.5) * (1.0 + contrast) + 0.5 + vec3(brightness);
        rgb = clamp(rgb, 0.0, 1.0);
        tex.rgb = rgb * tex.a;
    }

    fragColor = tex * (mask * qt_Opacity);
}
