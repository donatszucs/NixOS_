#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 shadowColor;
    // Per-corner radii ordered for Qt top-down UV: (rBR, rTR, rBL, rTL).
    vec4 radii;
    vec2 totalSize;
    vec2 halfSize;
    vec2 ambientOffset;
    vec2 contactOffset;
    float ambientBlur;
    float ambientSpread;
    float ambientEnabled;
    float ambientOpacity;
    float contactBlur;
    float contactSpread;
    float contactOpacity;
};

float sdRoundedBox(vec2 p, vec2 b, vec4 r) {
    r.xy = (p.x > 0.0) ? r.xy : r.zw;
    r.x  = (p.y > 0.0) ? r.x  : r.y;
    vec2 q = abs(p) - b + r.x;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

float gaussShadow(float d, float blur) {
    float sigma = max(blur * 0.5, 0.5);
    float s = clamp(0.5 - 0.5 * tanh(d / (sigma * 1.41421356)), 0.0, 1.0);
    float fade = 1.0 - smoothstep(blur * 1.1, blur * 2.1, d);
    return s * fade;
}

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * totalSize;
    float dCut = sdRoundedBox(p, halfSize, radii);
    float cutout = smoothstep(-0.5, 0.5, dCut);

    float aAmb = 0.0;
    if (ambientEnabled > 0.5 && ambientOpacity > 0.001) {
        vec4 rA = max(radii + vec4(ambientSpread), vec4(0.0));
        float dAmb = sdRoundedBox(p - ambientOffset, halfSize + vec2(ambientSpread), rA);
        aAmb = gaussShadow(dAmb, max(ambientBlur, 1.0)) * ambientOpacity;
    }

    float aCon = 0.0;
    if (contactOpacity > 0.001) {
        vec4 rC = max(radii + vec4(contactSpread), vec4(0.0));
        float dCon = sdRoundedBox(p - contactOffset, halfSize + vec2(contactSpread), rC);
        aCon = gaussShadow(dCon, max(contactBlur, 1.0)) * contactOpacity;
    }

    float alpha = (aAmb + aCon * (1.0 - aAmb)) * shadowColor.a * cutout * qt_Opacity;
    fragColor = vec4(shadowColor.rgb * alpha, alpha);
}
