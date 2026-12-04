#pragma once

#include "Core/Mesh.hpp"
#include <string>
#include <vector>

namespace zre {

struct GltfLoadResult {
    bool success = false;
    MeshData mesh;
    std::vector<std::string> warnings;
    std::string error;
};

class GltfLoader {
public:
    static GltfLoadResult LoadFromFile(const std::string& filePath);
    static GltfLoadResult LoadFromGlbBytes(const uint8_t* data, size_t size, const std::string& debugName);
    static GltfLoadResult LoadFromGltfJson(const std::string& jsonText, const std::string& baseDir, const std::string& debugName);
};

} // namespace zre
