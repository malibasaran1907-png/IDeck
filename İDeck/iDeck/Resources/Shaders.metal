#include <metal_stdlib>
using namespace metal;

struct AmbientUniforms {
    float4 timeAndResolution; // x = time, y = width, z = height, w = unused
    float4 primaryColor;
    float4 accentColor;
    float4 baseColor;
};

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

/// Full-screen triangle vertex shader (3 vertices, zero vertex buffers required).
vertex VertexOut ambientGamingVertex(uint vertexID [[vertex_id]]) {
    float2 positions[3] = {
        float2(-1.0, -1.0),
        float2( 3.0, -1.0),
        float2(-1.0,  3.0)
    };
    VertexOut out;
    out.position = float4(positions[vertexID], 0.0, 1.0);
    out.uv = (positions[vertexID] + 1.0) * 0.5;
    return out;
}

/// Subtle, power-conscious SteamOS-inspired dark atmospheric glow fragment shader.
fragment float4 ambientGamingFragment(
    VertexOut in [[stage_in]],
    constant AmbientUniforms &u [[buffer(0)]]
) {
    float2 uv = in.uv;
    float t = u.timeAndResolution.x * 0.28;

    float2 centerA = float2(0.22 + 0.12 * sin(t), 0.78 + 0.08 * cos(t * 0.8));
    float2 centerB = float2(0.80 + 0.10 * cos(t * 0.7), 0.25 + 0.12 * sin(t * 0.9));

    float distA = length(uv - centerA);
    float distB = length(uv - centerB);

    float glowA = exp(-distA * 3.1) * 0.22;
    float glowB = exp(-distB * 3.4) * 0.16;

    // Gentle vignette to keep edges dark and high-contrast for UI legibility.
    float vignette = smoothstep(1.25, 0.2, length(uv - float2(0.5, 0.5)));

    float3 col = u.baseColor.rgb;
    col += u.primaryColor.rgb * glowA;
    col += u.accentColor.rgb * glowB;
    col *= mix(0.76, 1.04, vignette);

    return float4(col, 1.0);
}
