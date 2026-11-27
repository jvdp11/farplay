#version 440

// The menu backdrop: a deep gradient, three slow glows, and ribbons of light
// drifting across it, all in the theme's colors. Everything is computed per
// pixel and dithered, so the gradients stay smooth instead of banding.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float aspect;
    float strength;
    float vignette;
    vec4 base;
    vec4 deep;
    vec4 tintA;
    vec4 tintB;
    vec4 tintC;
};

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float glow(vec2 p, vec2 center, float radius) {
    vec2 d = p - center;
    return exp(-dot(d, d) / (radius * radius));
}

// One ribbon: a wide soft band with a fine bright thread through its middle.
float ribbon(vec2 p, float t, float seed, out float thread) {
    float y = 0.5
        + 0.16 * sin(p.x * 1.10 + t * 0.110 + seed * 1.7)
        + 0.07 * sin(p.x * 2.60 - t * 0.083 + seed * 4.1)
        + 0.03 * sin(p.x * 5.30 + t * 0.057 + seed * 9.3);
    float d = p.y - y;
    // The band swells and thins along its length.
    float swell = 0.5 + 0.5 * sin(p.x * 0.80 + t * 0.047 + seed * 2.3);
    float width = mix(0.035, 0.11, swell);
    thread = exp(-d * d / 0.000009) * (0.35 + 0.65 * swell);
    return exp(-d * d / (width * width)) * (0.35 + 0.65 * swell);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = vec2(uv.x * aspect, uv.y);
    float t = time;

    vec3 col = mix(base.rgb, deep.rgb, smoothstep(0.0, 1.0, uv.y * 0.85 + 0.15 * uv.x));

    // Glows wander on slow, unrelated orbits.
    vec2 a = vec2(aspect * (0.28 + 0.16 * sin(t * 0.031)), 0.18 + 0.14 * cos(t * 0.027));
    vec2 b = vec2(aspect * (0.78 + 0.14 * cos(t * 0.023)), 0.62 + 0.18 * sin(t * 0.019));
    vec2 c = vec2(aspect * (0.55 + 0.22 * sin(t * 0.017 + 2.0)), 0.95 + 0.10 * cos(t * 0.029));
    col += tintA.rgb * glow(p, a, 0.55) * 0.55 * strength;
    col += tintB.rgb * glow(p, b, 0.50) * 0.45 * strength;
    col += tintC.rgb * glow(p, c, 0.60) * 0.40 * strength;

    // Ribbons sit in the lower half, like light on water.
    vec2 rp = vec2(p.x, (uv.y - 0.22) * 1.25);
    float th;
    float r1 = ribbon(rp, t, 0.0, th);
    col += mix(tintA.rgb, tintB.rgb, 0.5 + 0.5 * sin(p.x + t * 0.05)) * r1 * 0.22 * strength;
    col += vec3(1.0) * th * 0.10 * strength;
    float r2 = ribbon(rp + vec2(0.7, 0.07), t * 0.8, 1.0, th);
    col += mix(tintB.rgb, tintC.rgb, 0.5 + 0.5 * cos(p.x * 0.7 - t * 0.04)) * r2 * 0.18 * strength;
    col += vec3(1.0) * th * 0.07 * strength;
    float r3 = ribbon(rp + vec2(1.9, -0.06), t * 1.15, 2.0, th);
    col += mix(tintC.rgb, tintA.rgb, 0.5 + 0.5 * sin(p.x * 1.3 + t * 0.03)) * r3 * 0.14 * strength;
    col += vec3(1.0) * th * 0.05 * strength;

    // Corners fall away, which keeps the eye on the middle.
    vec2 v = uv - 0.5;
    col *= 1.0 - 0.55 * dot(v, v) * vignette;

    // A pixel of noise hides the steps between neighbouring 8-bit shades.
    float n = hash(gl_FragCoord.xy) + hash(gl_FragCoord.xy + 17.0) - 1.0;
    col += n / 255.0;

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
