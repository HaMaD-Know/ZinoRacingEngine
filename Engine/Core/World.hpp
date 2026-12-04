#pragma once

#include "Core/Json.hpp"
#include "Core/Math.hpp"
#include "Core/Mesh.hpp"
#include "Core/Track.hpp"

#include <string>

namespace zre {

struct EnvironmentSettings {
    float timeOfDay = 15.5f;   // 0..24 hours
    std::string weather = "Clear"; // Clear, Sunset, Overcast, Rain, Fog, Night
    float fogDensity = 0.08f;  // 0..1
    float wetness = 0.05f;     // 0..1
    float windStrength = 0.25f;

    Vec3 sunDirection{0.45f, 0.85f, 0.35f};
    Vec3 sunColor{1.0f, 0.96f, 0.90f};
    float sunIntensity = 2.6f;
    Vec3 skyZenith{0.055f, 0.105f, 0.210f};
    Vec3 skyHorizon{0.240f, 0.320f, 0.430f};
    Vec3 fogColor{0.22f, 0.29f, 0.38f};

    void ApplyWeatherPreset(const std::string& preset);
    void RecomputeLighting();
    JsonValue ToJson() const;
    bool FromJson(const JsonValue& j);
};

struct TerrainConfig {
    bool enabled = true;
    int seed = 42;
    int gridSize = 48;
    float worldSize = 260.0f;
    float maxHeight = 16.0f;
    float trackClearance = 4.5f;

    JsonValue ToJson() const;
    bool FromJson(const JsonValue& j);
};

class WorldBuilder {
public:
    static float SampleTerrainHeight(const TerrainConfig& cfg, float x, float z,
                                     const std::vector<TrackSample>& trackSamples);
    static MeshData GenerateTerrainMesh(const TerrainConfig& cfg, const TrackDefinition& track);
};

} // namespace zre
