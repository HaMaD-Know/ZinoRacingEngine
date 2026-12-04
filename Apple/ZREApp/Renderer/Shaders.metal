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
    float2 uv;
    float4 vertexColor;
    float4 lightSpacePos;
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

struct ParticleVertexOut {
    float4 clipPos [[position]];
    float2 quadUV;
    float4 color;
};

// MARK: - Shadow Depth Pass

vertex float4 shadowVertex(MeshVertexIn in [[stage_in]],
                           constant ZREFrameUniforms& frame [[buffer(1)]],
                           constant ZREObjectUniforms& obj [[buffer(2)]]) {
    float4 wp = obj.modelMatrix * float4(in.pos, 1.0);
    return frame.lightViewProjMatrix * wp;
}

// MARK: - Dynamic Day/Night Sky Shader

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

    float3 zenith = frame.skyZenith.rgb;
    float3 horizon = frame.skyHorizon.rgb;
    float3 ground = horizon * 0.28;

    float3 col = (h >= 0.0)
        ? mix(horizon, zenith, pow(h, 0.55))
        : mix(horizon * 0.65, ground, pow(-h, 0.40));

    float sunDot = max(dot(dir, normalize(frame.sunDirection.xyz)), 0.0);
    col += frame.sunColor.rgb * (pow(sunDot, 160.0) * 0.8 + pow(sunDot, 12.0) * 0.12);
    return float4(col, 1.0);
}

// MARK: - PBR Mesh Shader with Shadows, Point Lights, Wetness & Fog

vertex MeshVertexOut pbrVertex(MeshVertexIn in [[stage_in]],
                               constant ZREFrameUniforms& frame [[buffer(1)]],
                               constant ZREObjectUniforms& obj [[buffer(2)]]) {
    MeshVertexOut out;
    float4 wp = obj.modelMatrix * float4(in.pos, 1.0);
    out.worldPos = wp.xyz;
    out.clipPos = frame.viewProjMatrix * wp;
    out.worldNormal = normalize((obj.normalMatrix * float4(in.normal, 0.0)).xyz);
    out.uv = in.uv;
    out.vertexColor = in.color;
    out.lightSpacePos = frame.lightViewProjMatrix * wp;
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

static float computeShadowPCF(float4 lightSpacePos,
                              float NdotL,
                              depth2d<float> shadowMap,
                              sampler shadowSamp) {
    float3 proj = lightSpacePos.xyz / max(lightSpacePos.w, 1e-5);
    float2 uv = float2(proj.x * 0.5 + 0.5, 0.5 - proj.y * 0.5);
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0 || proj.z <= 0.0 || proj.z >= 1.0) {
        return 1.0;
    }

    float bias = max(0.0035 * (1.0 - NdotL), 0.0012);
    float2 texel = 1.0 / float2(shadowMap.get_width(), shadowMap.get_height());
    float lit = 0.0;
    for (int x = -1; x <= 1; ++x) {
        for (int y = -1; y <= 1; ++y) {
            float d = shadowMap.sample(shadowSamp, uv + float2(x, y) * texel);
            lit += (proj.z - bias <= d) ? 1.0 : 0.0;
        }
    }
    return lit / 9.0;
}

fragment float4 pbrFragment(MeshVertexOut in [[stage_in]],
                            constant ZREFrameUniforms& frame [[buffer(1)]],
                            constant ZREObjectUniforms& obj [[buffer(2)]],
                            depth2d<float> shadowMap [[texture(0)]],
                            texture2d<float> albedoTex [[texture(1)]],
                            sampler shadowSamp [[sampler(0)]],
                            sampler texSamp [[sampler(1)]]) {
    float4 texSample = (obj.emissive.w > 0.5) ? albedoTex.sample(texSamp, in.uv) : float4(1.0);
    float3 albedo = obj.baseColor.rgb * in.vertexColor.rgb * texSample.rgb;

    float wetness = clamp(frame.skyHorizon.w, 0.0, 1.0);
    float metallic = clamp(obj.pbrParams.x, 0.0, 1.0);
    float roughness = clamp(obj.pbrParams.y * mix(1.0, 0.35, wetness), 0.04, 1.0);
    float clearcoat = clamp(max(obj.pbrParams.z, wetness * 0.65), 0.0, 1.0);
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

    float shadow = computeShadowPCF(in.lightSpacePos, NdotL, shadowMap, shadowSamp);
    float3 radiance = frame.sunColor.rgb * frame.sunDirection.w;
    float3 Lo = (diffuse + specular) * radiance * NdotL * shadow;

    if (clearcoat > 0.01) {
        float Dc = distributionGGX(NdotH, 0.08);
        float3 Fc = fresnelSchlick(max(dot(H, V), 0.0), float3(0.04));
        Lo += clearcoat * Dc * Fc * 0.28 * radiance * NdotL * shadow;
    }

    // Point lights (up to 8)
    int lightCount = clamp((int)frame.fogColor.w, 0, 8);
    for (int i = 0; i < lightCount; ++i) {
        float3 toL = frame.pointLightPosRange[i].xyz - in.worldPos;
        float dist = length(toL);
        float range = max(frame.pointLightPosRange[i].w, 0.1);
        if (dist < range) {
            float3 Lp = toL / max(dist, 1e-4);
            float3 Hp = normalize(V + Lp);
            float NdotLp = max(dot(N, Lp), 0.0);
            float att = clamp(1.0 - dist / range, 0.0, 1.0);
            att *= att;
            float3 pCol = frame.pointLightColorIntensity[i].rgb * frame.pointLightColorIntensity[i].w * att;
            float Dp = distributionGGX(max(dot(N, Hp), 0.0), roughness);
            Lo += (albedo * 0.3183 + Dp * 0.15) * pCol * NdotLp;
        }
    }

    // Hemisphere IBL
    float hemi = N.y * 0.5 + 0.5;
    float3 skyAmb = mix(frame.skyHorizon.rgb, frame.skyZenith.rgb, 0.45) * 0.9;
    float3 groundAmb = float3(0.08, 0.08, 0.09);
    float3 envDiff = mix(groundAmb, skyAmb, hemi) * albedo * (1.0 - metallic * 0.65);

    float3 R = reflect(-V, N);
    float refH = clamp(R.y * 0.5 + 0.5, 0.0, 1.0);
    float3 envSpec = mix(groundAmb, skyAmb * 1.45, refH) * F0 * (1.0 - roughness * 0.72);

    float3 color = Lo + (envDiff + envSpec) * frame.sunColor.w + obj.emissive.rgb;

    // Distance exponential fog
    float fogDensity = clamp(frame.skyZenith.w, 0.0, 1.0);
    if (fogDensity > 0.005) {
        float viewDist = length(frame.cameraPos.xyz - in.worldPos);
        float fogFactor = 1.0 - exp(-viewDist * fogDensity * 0.012);
        color = mix(color, frame.fogColor.rgb, clamp(fogFactor, 0.0, 0.92));
    }

    if (selected > 0.5) {
        float rim = pow(1.0 - NdotV, 2.5);
        color += float3(1.0, 0.65, 0.15) * (0.14 + 0.55 * rim);
    }

    color = acesFilm(color);
    color = pow(color, float3(1.0 / 2.2));
    return float4(color, obj.baseColor.a * texSample.a);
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

    float2 coord1 = worldPos.xz;
    float2 deriv1 = fwidth(coord1);
    float2 grid1 = abs(fract(coord1 - 0.5) - 0.5) / max(deriv1, float2(1e-4));
    float line1 = 1.0 - min(min(grid1.x, grid1.y), 1.0);

    float2 coord10 = worldPos.xz * 0.1;
    float2 deriv10 = fwidth(coord10);
    float2 grid10 = abs(fract(coord10 - 0.5) - 0.5) / max(deriv10, float2(1e-4));
    float line10 = 1.0 - min(min(grid10.x, grid10.y), 1.0);

    float3 col = float3(0.28, 0.30, 0.34);
    float alpha = max(line1 * 0.25, line10 * 0.50);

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

// MARK: - 3D Transform Gizmo & Racing Line Overlay Shader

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

// MARK: - Instanced Camera-Facing Particle Billboards

vertex ParticleVertexOut particleVertex(uint vid [[vertex_id]],
                                        uint iid [[instance_id]],
                                        device const ZREParticleGPU* particles [[buffer(0)]],
                                        constant ZREFrameUniforms& frame [[buffer(1)]]) {
    const float2 offsets[6] = {
        float2(-0.5, -0.5), float2( 0.5, -0.5), float2( 0.5,  0.5),
        float2(-0.5, -0.5), float2( 0.5,  0.5), float2(-0.5,  0.5)
    };
    const float2 uvs[6] = {
        float2(0.0, 0.0), float2(1.0, 0.0), float2(1.0, 1.0),
        float2(0.0, 0.0), float2(1.0, 1.0), float2(0.0, 1.0)
    };

    ZREParticleGPU p = particles[iid];
    float2 off = offsets[vid] * p.posSize.w;
    float3 worldPos = p.posSize.xyz
                    + frame.cameraRight.xyz * off.x
                    + frame.cameraUp.xyz * off.y;

    ParticleVertexOut out;
    out.clipPos = frame.viewProjMatrix * float4(worldPos, 1.0);
    out.quadUV = uvs[vid];
    out.color = p.color;
    return out;
}

fragment float4 particleFragment(ParticleVertexOut in [[stage_in]]) {
    float2 centered = in.quadUV * 2.0 - 1.0;
    float r2 = dot(centered, centered);
    if (r2 > 1.0) discard_fragment();
    float soft = (1.0 - r2);
    soft = soft * soft;
    return float4(in.color.rgb, in.color.a * soft);
}
