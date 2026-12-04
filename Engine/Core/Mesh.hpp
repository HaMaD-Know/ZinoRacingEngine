#pragma once

#include "Core/Math.hpp"
#include <cstdint>
#include <string>
#include <unordered_map>
#include <vector>

namespace zre {

struct Vertex {
    float pos[3];
    float normal[3];
    float uv[2];
    float color[4];
};
static_assert(sizeof(Vertex) == 48, "Vertex must be 48 bytes tightly packed");

struct MeshData {
    std::string key;
    std::string name;
    std::string sourceAssetGuid;
    std::vector<Vertex> vertices;
    std::vector<uint32_t> indices;
    std::vector<uint8_t> embeddedBaseColorImage;
    std::string embeddedBaseColorMime;
    AABB bounds;

    void RecalculateBounds();
    void RecalculateFlatNormalsIfZero();
};

class MeshLibrary {
public:
    MeshLibrary();

    void RegisterBuiltinMeshes();
    void RegisterMesh(const std::string& key, MeshData mesh);
    const MeshData* FindMesh(const std::string& key) const;
    bool HasMesh(const std::string& key) const;
    std::vector<std::string> ListKeys() const;

    static MeshData CreateCube(float size = 1.0f);
    static MeshData CreateSphere(float radius = 0.5f, int rings = 16, int sectors = 28);
    static MeshData CreatePlane(float width = 10.0f, float depth = 10.0f);
    static MeshData CreateCylinder(float radius = 0.5f, float height = 1.0f, int segments = 24);
    static MeshData CreateCone(float radius = 0.5f, float height = 1.0f, int segments = 24);
    static MeshData CreateTrackPad(float width = 18.0f, float length = 72.0f);
    static MeshData CreateSampleRaceCar();

private:
    std::unordered_map<std::string, MeshData> meshes_;
};

} // namespace zre
