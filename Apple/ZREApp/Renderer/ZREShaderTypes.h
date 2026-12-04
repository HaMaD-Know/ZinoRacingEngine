#ifndef ZRE_SHADER_TYPES_H
#define ZRE_SHADER_TYPES_H

#include <simd/simd.h>

typedef struct {
    simd_float4x4 viewProjMatrix;
    simd_float4x4 invViewProjMatrix;
    simd_float4x4 lightViewProjMatrix;
    simd_float4 cameraPos;      // xyz, w = time
    simd_float4 cameraRight;    // xyz normalized right vector, w = unused
    simd_float4 cameraUp;       // xyz normalized up vector, w = unused
    simd_float4 sunDirection;   // xyz normalized dir toward light, w = sun intensity
    simd_float4 sunColor;       // rgb, w = ambient intensity
    simd_float4 skyZenith;      // rgb, w = fogDensity
    simd_float4 skyHorizon;     // rgb, w = wetness
    simd_float4 fogColor;       // rgb, w = pointLightCount
    simd_float4 pointLightPosRange[8];
    simd_float4 pointLightColorIntensity[8];
} ZREFrameUniforms;

typedef struct {
    simd_float4 posSize;        // xyz world position, w = billboard size
    simd_float4 color;          // rgba
} ZREParticleGPU;

typedef struct {
    simd_float4x4 modelMatrix;
    simd_float4x4 normalMatrix;
    simd_float4 baseColor;
    simd_float4 pbrParams;      // x = metallic, y = roughness, z = clearcoat, w = selected
    simd_float4 emissive;       // rgb, w = hasTexture (1.0 or 0.0)
} ZREObjectUniforms;

#endif /* ZRE_SHADER_TYPES_H */
