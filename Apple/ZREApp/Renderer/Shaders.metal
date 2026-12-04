#include <metal_stdlib>
using namespace metal;

#include "ZREShaderTypes.h"

struct MeshVertexIn {
    float3 pos [[attribute(0)]];
    float3 normal [[attribute(1)]];
    float2 uv [[attribute(2)]];
    float4 color [[attribute(3)]];
};

struct MeshVertexOut {
    float4 clipPos [[position]];
    float3 worldPos;
    float3 worldNormal;
    float4 vertexColor;
};

struct SkyVertexOut {
    float4 clipPos [[position]];
    float2 ndc;
};

struct GridVertexOut {
    float4 clipPos [[position]];
    float3 nearPoint;
    float3 farPoint;
};

struct GizmoVertexIn {
    float3 pos [[attribute(0)]];
    float4 color [[attribute(1)]];
};

struct GizmoVertexOut {
    float4 clipPos [[position]];
    float4 color;
};

// MARK: - Sky Shader

vertex SkyVertexOut skyVertex(uint vid [[vertex_id]]) {
    float2 positions[3] = {
        float2(-1.0, -1.0),
        float2( 3.0, -1.0),
        float2(-1.0,  3.0)
    };
    SkyVertexOut out;
    out.clipPos = float4(positions[vid], 0.9999, 1.0);
    out.ndc = positions[vid];
    return out;
}

fragment float4 skyFragment(SkyVertexOut in [[stage_in]],
                            constant ZREFrameUniforms& frame [[buffer(0)]]) {
    float4 farWorld = frame.invViewProjMatrix * float4(in.ndc, 1.0, 1.0);
    float3 dir = normalize(farWorld.xyz / max(abs(farWorld.w), 1e-5) - frame.cameraPos.xyz);
    float h = clamp(dir.y, -1.0, 1.0);

    float3 zenith = float3(0.055, 0.105, 0.210);
    float3 horizon = float3(0.240, 0.320, 0.430);
    float3 ground = float3(0.070, 0.075, 0.085);

    float3 col = (h >= 0.0)
        ? mix(horizon, zenith, pow(h, 0.55))
        : mix(horizon * 0.65, ground, pow(-h, 0.40));

    // Sun disc glow
    float sunDot = max(dot(dir, normalize(frame.sunDirection.xyz)), 0.0);
    col += frame.sunColor.rgb * (pow(sunDot, 160.0) * 0.8 + pow(sunDot, 12.0) * 0.12);

    return float4(col, 1.0);
}

// MARK: - PBR Mesh Shader

vertex MeshVertexOut pbrVertex(MeshVertexIn in [[stage_in]],
                               constant ZREFrameUniforms& frame [[buffer(1)]],
                               constant ZREObjectUniforms& obj [[buffer(2)]]) {
    MeshVertexOut out;
    float4 wp = obj.modelMatrix * float4(in.pos, 1.0);
    out.worldPos = wp.xyz;
    out.clipPos = frame.viewProjMatrix * wp;
    out.worldNormal = normalize((obj.normalMatrix * float4(in.normal, 0.0)).xyz);
    out.vertexColor = in.color;
    return out;
}

static float3 fresnelSchlick(float cosTheta, float3 F0) {
    return F0 + (1.0 - F0) * pow(clamp(1.0 - cosTheta, 0.0, 1.0), 5.0);
}

static float distributionGGX(float NdotH, float roughness) {
    float a = roughness * roughness;
    float a2 = a * a;
    float denom = (NdotH * NdotH) * (a2 - 1.0) + 1.0;
    return a2 / max(3.14159265 * denom * denom, 1e-5);
}

static float geometrySmith(float NdotV, float NdotL, float roughness) {
    float r = roughness + 1.0;
    float k = (r * r) / 8.0;
    float ggxV = NdotV / (NdotV * (1.0 - k) + k);
    float ggxL = NdotL / (NdotL * (1.0 - k) + k);
    return ggxV * ggxL;
}

static float3 acesFilm(float3 x) {
    float a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14;
    return clamp((x * (a * x + b)) / (x * (c * x + d) + e), 0.0, 1.0);
}

fragment float4 pbrFragment(MeshVertexOut in [[stage_in]],
                            constant ZREFrameUniforms& frame [[buffer(1)]],
                            constant ZREObjectUniforms& obj [[buffer(2)]]) {
    float3 albedo = obj.baseColor.rgb * in.vertexColor.rgb;
    float metallic = clamp(obj.pbrParams.x, 0.0, 1.0);
    float roughness = clamp(obj.pbrParams.y, 0.04, 1.0);
    float clearcoat = clamp(obj.pbrParams.z, 0.0, 1.0);
    float selected = obj.pbrParams.w;

    float3 N = normalize(in.worldNormal);
    float3 V = normalize(frame.cameraPos.xyz - in.worldPos);
    float3 L = normalize(frame.sunDirection.xyz);
    float3 H = normalize(V + L);

    float NdotV = max(dot(N, V), 0.001);
    float NdotL = max(dot(N, L), 0.0);
    float NdotH = max(dot(N, H), 0.0);

    float3 F0 = mix(float3(0.04), albedo, metallic);
    float3 F = fresnelSchlick(max(dot(H, V), 0.0), F0);
    float D = distributionGGX(NdotH, roughness);
    float G = geometrySmith(NdotV, NdotL, roughness);

    float3 specular = (D * G * F) / max(4.0 * NdotV * NdotL, 0.001);
    float3 kD = (1.0 - F) * (1.0 - metallic);
    float3 diffuse = kD * albedo / 3.14159265;

    float3 radiance = frame.sunColor.rgb * frame.sunDirection.w;
    float3 Lo = (diffuse + specular) * radiance * NdotL;

    // Automotive clearcoat lobe
    if (clearcoat > 0.01) {
        float Dc = distributionGGX(NdotH, 0.08);
        float3 Fc = fresnelSchlick(max(dot(H, V), 0.0), float3(0.04));
        Lo += clearcoat * Dc * Fc * 0.25 * radiance * NdotL;
    }

    // Hemisphere IBL approximation
    float hemi = N.y * 0.5 + 0.5;
    float3 skyAmb = float3(0.26, 0.34, 0.48);
    float3 groundAmb = float3(0.11, 0.10, 0.10);
    float3 envDiff = mix(groundAmb, skyAmb, hemi) * albedo * (1.0 - metallic * 0.65);

    float3 R = reflect(-V, N);
    float refH = clamp(R.y * 0.5 + 0.5, 0.0, 1.0);
    float3 envSpec = mix(groundAmb, skyAmb * 1.4, refH) * F0 * (1.0 - roughness * 0.75);

    float3 color = Lo + (envDiff + envSpec) * frame.sunColor.w + obj.emissive.rgb;

    // Selection Fresnel rim highlight
    if (selected > 0.5) {
        float rim = pow(1.0 - NdotV, 2.5);
        color += float3(1.0, 0.65, 0.15) * (0.14 + 0.55 * rim);
    }

    color = acesFilm(color);
    color = pow(color, float3(1.0 / 2.2));
    return float4(color, obj.baseColor.a);
}

// MARK: - Procedural Anti-Aliased World Grid Shader

static float3 unprojectPoint(float2 ndc, float z, float4x4 invVP) {
    float4 p = invVP * float4(ndc, z, 1.0);
    return p.xyz / p.w;
}

vertex GridVertexOut gridVertex(uint vid [[vertex_id]],
                                constant ZREFrameUniforms& frame [[buffer(0)]]) {
    float2 quad[6] = {
        float2(-1.0, -1.0), float2( 1.0, -1.0), float2( 1.0,  1.0),
        float2(-1.0, -1.0), float2( 1.0,  1.0), float2(-1.0,  1.0)
    };
    float2 p = quad[vid];
    GridVertexOut out;
    out.clipPos = float4(p, 0.0, 1.0);
    out.nearPoint = unprojectPoint(p, 0.0, frame.invViewProjMatrix);
    out.farPoint = unprojectPoint(p, 1.0, frame.invViewProjMatrix);
    return out;
}

struct GridFragOut {
    float4 color [[color(0)]];
    float depth [[depth(any)]];
};

fragment GridFragOut gridFragment(GridVertexOut in [[stage_in]],
                                  constant ZREFrameUniforms& frame [[buffer(0)]]) {
    GridFragOut out;
    float denom = in.farPoint.y - in.nearPoint.y;
    if (abs(denom) < 1e-6) discard_fragment();

    float t = -in.nearPoint.y / denom;
    if (t <= 0.0 || t >= 1.0) discard_fragment();

    float3 worldPos = in.nearPoint + t * (in.farPoint - in.nearPoint);
    float4 clipPos = frame.viewProjMatrix * float4(worldPos, 1.0);
    float ndcDepth = clipPos.z / clipPos.w;
    if (ndcDepth <= 0.0 || ndcDepth >= 1.0) discard_fragment();
    out.depth = ndcDepth;

    // 1m minor grid, 10m major grid
    float2 coord1 = worldPos.xz;
    float2 deriv1 = fwidth(coord1);
    float2 grid1 = abs(fract(coord1 - 0.5) - 0.5) / max(deriv1, float2(1e-4));
    float line1 = 1.0 - min(min(grid1.x, grid1.y), 1.0);

    float2 coord10 = worldPos.xz * 0.1;
    float2 deriv10 = fwidth(coord10);
    float2 grid10 = abs(fract(coord10 - 0.5) - 0.5) / max(deriv10, float2(1e-4));
    float line10 = 1.0 - min(min(grid10.x, grid10.y), 1.0);

    float3 col = float3(0.28, 0.30, 0.34);
    float alpha = max(line1 * 0.28, line10 * 0.55);

    // World axes X (red) & Z (blue)
    float axisWidth = 0.05;
    if (abs(worldPos.z) < axisWidth + deriv1.y) {
        col = float3(0.92, 0.25, 0.25);
        alpha = max(alpha, 0.85);
    }
    if (abs(worldPos.x) < axisWidth + deriv1.x) {
        col = float3(0.25, 0.56, 0.95);
        alpha = max(alpha, 0.85);
    }

    float dist = length(worldPos.xz - frame.cameraPos.xz);
    float fade = clamp(1.0 - dist / 140.0, 0.0, 1.0);
    alpha *= fade * fade;
    if (alpha < 0.01) discard_fragment();

    out.color = float4(col, alpha);
    return out;
}

// MARK: - 3D Transform Gizmo Shader

vertex GizmoVertexOut gizmoVertex(GizmoVertexIn in [[stage_in]],
                                  constant ZREFrameUniforms& frame [[buffer(1)]]) {
    GizmoVertexOut out;
    out.clipPos = frame.viewProjMatrix * float4(in.pos, 1.0);
    out.color = in.color;
    return out;
}

fragment float4 gizmoFragment(GizmoVertexOut in [[stage_in]]) {
    return in.color;
}
