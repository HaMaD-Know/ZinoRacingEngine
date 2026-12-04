#ifndef ZRE_SHADER_TYPES_H
#define ZRE_SHADER_TYPES_H

#include <simd/simd.h>

typedef struct {
    simd_float4x4 viewProjMatrix;
    simd_float4x4 invViewProjMatrix;
    simd_float4 cameraPos;      // xyz, w = time
    simd_float4 sunDirection;   // xyz normalized dir toward light, w = sun intensity
    simd_float4 sunColor;       // rgb, w = ambient intensity
} ZREFrameUniforms;

typedef struct {
    simd_float4x4 modelMatrix;
    simd_float4x4 normalMatrix;
    simd_float4 baseColor;
    simd_float4 pbrParams;      // x = metallic, y = roughness, z = clearcoat, w = selected (1.0 or 0.0)
    simd_float4 emissive;       // rgb, w = unused
} ZREObjectUniforms;

#endif /* ZRE_SHADER_TYPES_H */
