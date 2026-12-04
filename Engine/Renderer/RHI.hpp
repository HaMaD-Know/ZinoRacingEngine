#pragma once

#include <cstdint>
#include <string>

namespace zre::rhi {

enum class RenderBackendKind {
    Metal,
    Vulkan,
    Direct3D12,
    WebGPU,
    OpenGLWin32,
    Headless
};

struct DeviceCapabilities {
    RenderBackendKind backend = RenderBackendKind::Headless;
    std::string deviceName = "Unknown";
    uint32_t maxTextureDimension2D = 4096;
    uint32_t maxMsaaSamples = 1;
    bool supportsDepthShadows = true;
    bool supportsInstancing = true;
    bool supportsCompute = false;
};

struct BufferDesc {
    uint64_t sizeBytes = 0;
    bool vertex = false;
    bool index = false;
    bool uniform = false;
    bool dynamic = false;
};

struct TextureDesc {
    uint32_t width = 1;
    uint32_t height = 1;
    uint32_t sampleCount = 1;
    bool depthStencil = false;
    bool renderTarget = false;
};

struct PipelineDesc {
    std::string vertexEntry;
    std::string fragmentEntry;
    bool depthWrite = true;
    bool alphaBlend = false;
    uint32_t sampleCount = 1;
};

class IRenderDevice {
public:
    virtual ~IRenderDevice() = default;
    virtual DeviceCapabilities GetCapabilities() const = 0;
    virtual bool BeginFrame() = 0;
    virtual void EndFrame() = 0;
};

inline const char* BackendKindToString(RenderBackendKind k) {
    switch (k) {
        case RenderBackendKind::Metal: return "Metal";
        case RenderBackendKind::Vulkan: return "Vulkan";
        case RenderBackendKind::Direct3D12: return "Direct3D 12";
        case RenderBackendKind::WebGPU: return "WebGPU";
        case RenderBackendKind::OpenGLWin32: return "OpenGL (Win32)";
        case RenderBackendKind::Headless: return "Headless";
    }
    return "Unknown";
}

} // namespace zre::rhi
