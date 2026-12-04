#include "Core/World.hpp"

#include <algorithm>
#include <cmath>
#include <cstdint>

namespace zre {

void EnvironmentSettings::ApplyWeatherPreset(const std::string& preset) {
    weather = preset;
    if (preset == "Sunset") {
        timeOfDay = 18.2f;
        fogDensity = 0.16f;
        wetness = 0.08f;
    } else if (preset == "Overcast") {
        timeOfDay = 13.0f;
        fogDensity = 0.28f;
        wetness = 0.25f;
    } else if (preset == "Rain") {
        timeOfDay = 16.5f;
        fogDensity = 0.45f;
        wetness = 0.92f;
        windStrength = 0.70f;
    } else if (preset == "Fog") {
        timeOfDay = 7.5f;
        fogDensity = 0.80f;
        wetness = 0.35f;
    } else if (preset == "Night") {
        timeOfDay = 22.5f;
        fogDensity = 0.18f;
        wetness = 0.20f;
    } else {
        weather = "Clear";
        timeOfDay = 15.0f;
        fogDensity = 0.06f;
        wetness = 0.0f;
        windStrength = 0.2f;
    }
    RecomputeLighting();
}

void EnvironmentSettings::RecomputeLighting() {
    float hour = std::fmod(std::fmod(timeOfDay, 24.0f) + 24.0f, 24.0f);
    // Sun arc: sunrise ~6h, zenith ~12h, sunset ~18h
    float angle = ((hour - 6.0f) / 12.0f) * kPi;
    float elev = std::sin(angle);
    float horiz = std::cos(angle);

    if (elev >= 0.05f) {
        sunDirection = Normalize({horiz * 0.75f, elev, 0.38f});
        float warm = std::clamp(1.0f - (elev - 0.1f) * 1.4f, 0.0f, 1.0f);
        sunColor = Lerp({1.0f, 0.97f, 0.92f}, {1.0f, 0.56f, 0.28f}, warm);
        sunIntensity = 1.2f + elev * 1.8f;
        skyZenith = Lerp({0.055f, 0.11f, 0.23f}, {0.10f, 0.08f, 0.16f}, warm);
        skyHorizon = Lerp({0.26f, 0.35f, 0.47f}, {0.62f, 0.32f, 0.22f}, warm);
    } else {
        // Moonlit night
        sunDirection = Normalize({0.35f, 0.65f, -0.45f});
        sunColor = {0.55f, 0.68f, 0.96f};
        sunIntensity = 0.55f;
        skyZenith = {0.015f, 0.022f, 0.055f};
        skyHorizon = {0.045f, 0.065f, 0.120f};
    }

    if (weather == "Overcast" || weather == "Rain" || weather == "Fog") {
        float dim = (weather == "Rain") ? 0.55f : 0.72f;
        sunIntensity *= dim;
        skyZenith = Lerp(skyZenith, {0.15f, 0.18f, 0.22f}, 0.65f);
        skyHorizon = Lerp(skyHorizon, {0.30f, 0.34f, 0.39f}, 0.70f);
    }
    fogColor = skyHorizon;
}

JsonValue EnvironmentSettings::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["timeOfDay"] = timeOfDay;
    j["weather"] = weather;
    j["fogDensity"] = fogDensity;
    j["wetness"] = wetness;
    j["windStrength"] = windStrength;
    auto v3 = [](const Vec3& v) {
        JsonValue a = JsonValue::MakeArray();
        a.PushBack(v.x); a.PushBack(v.y); a.PushBack(v.z);
        return a;
    };
    j["sunDirection"] = v3(sunDirection);
    j["sunColor"] = v3(sunColor);
    j["sunIntensity"] = sunIntensity;
    j["skyZenith"] = v3(skyZenith);
    j["skyHorizon"] = v3(skyHorizon);
    j["fogColor"] = v3(fogColor);
    return j;
}

bool EnvironmentSettings::FromJson(const JsonValue& j) {
    if (!j.IsObject()) return false;
    timeOfDay = j.Get("timeOfDay").AsFloat(15.0f);
    weather = j.Get("weather").AsString("Clear");
    fogDensity = j.Get("fogDensity").AsFloat(0.06f);
    wetness = j.Get("wetness").AsFloat(0.0f);
    windStrength = j.Get("windStrength").AsFloat(0.25f);
    RecomputeLighting();
    return true;
}

JsonValue TerrainConfig::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["enabled"] = enabled;
    j["seed"] = seed;
    j["gridSize"] = gridSize;
    j["worldSize"] = worldSize;
    j["maxHeight"] = maxHeight;
    j["trackClearance"] = trackClearance;
    return j;
}

bool TerrainConfig::FromJson(const JsonValue& j) {
    if (!j.IsObject()) return false;
    enabled = j.Get("enabled").AsBool(true);
    seed = j.Get("seed").AsInt(42);
    gridSize = std::clamp(j.Get("gridSize").AsInt(48), 8, 96);
    worldSize = std::clamp(j.Get("worldSize").AsFloat(260.0f), 60.0f, 800.0f);
    maxHeight = std::clamp(j.Get("maxHeight").AsFloat(16.0f), 0.0f, 80.0f);
    trackClearance = std::clamp(j.Get("trackClearance").AsFloat(4.5f), 0.0f, 30.0f);
    return true;
}

static float Hash2D(int x, int z, int seed) {
    uint32_t h = static_cast<uint32_t>(x * 374761393 + z * 668265263 + seed * 1442695041);
    h = (h ^ (h >> 13)) * 1274126177u;
    h ^= (h >> 16);
    return static_cast<float>(h & 0xFFFFu) / 65535.0f;
}

static float ValueNoise(float x, float z, int seed) {
    int ix = static_cast<int>(std::floor(x));
    int iz = static_cast<int>(std::floor(z));
    float fx = x - static_cast<float>(ix);
    float fz = z - static_cast<float>(iz);
    float ux = fx * fx * (3.0f - 2.0f * fx);
    float uz = fz * fz * (3.0f - 2.0f * fz);
    float a = Hash2D(ix, iz, seed);
    float b = Hash2D(ix + 1, iz, seed);
    float c = Hash2D(ix, iz + 1, seed);
    float d = Hash2D(ix + 1, iz + 1, seed);
    return (a + (b - a) * ux) + ((c + (d - c) * ux) - (a + (b - a) * ux)) * uz;
}

float WorldBuilder::SampleTerrainHeight(const TerrainConfig& cfg, float x, float z,
                                        const std::vector<TrackSample>& trackSamples) {
    if (!cfg.enabled) return -0.05f;
    float n1 = ValueNoise(x * 0.018f, z * 0.018f, cfg.seed);
    float n2 = ValueNoise(x * 0.045f, z * 0.045f, cfg.seed + 17) * 0.45f;
    float rawH = ((n1 + n2) / 1.45f - 0.35f) * cfg.maxHeight;

    TrackSample nearest;
    float dist = TrackBuilder::DistanceToTrackXZ(trackSamples, {x, 0.0f, z}, &nearest);
    float roadRadius = nearest.width * 0.5f + cfg.trackClearance;
    float blendBand = 16.0f;
    float roadY = nearest.position.y - 0.14f;

    if (trackSamples.empty()) return rawH;
    if (dist <= roadRadius) return roadY;
    float t = std::clamp((dist - roadRadius) / blendBand, 0.0f, 1.0f);
    t = t * t * (3.0f - 2.0f * t);
    return roadY + (rawH - roadY) * t;
}

MeshData WorldBuilder::GenerateTerrainMesh(const TerrainConfig& cfg, const TrackDefinition& track) {
    MeshData m;
    m.key = "world:terrain";
    m.name = "Procedural Terrain";
    if (!cfg.enabled) return m;

    auto trackSamples = TrackBuilder::SampleTrack(track, 14);
    int N = std::clamp(cfg.gridSize, 8, 96);
    float half = cfg.worldSize * 0.5f;
    float step = cfg.worldSize / static_cast<float>(N);

    for (int gz = 0; gz <= N; ++gz) {
        for (int gx = 0; gx <= N; ++gx) {
            float x = -half + static_cast<float>(gx) * step;
            float z = -half + static_cast<float>(gz) * step;
            float y = SampleTerrainHeight(cfg, x, z, trackSamples);

            float hNorm = std::clamp((y + 2.0f) / std::max(cfg.maxHeight, 1.0f), 0.0f, 1.0f);
            Vec3 col = Lerp({0.18f, 0.30f, 0.15f}, {0.36f, 0.34f, 0.30f}, std::clamp(hNorm * 1.3f, 0.0f, 1.0f));
            if (hNorm > 0.72f) {
                col = Lerp(col, {0.62f, 0.62f, 0.65f}, (hNorm - 0.72f) / 0.28f);
            }
            col.x = std::clamp(col.x, 0.05f, 1.0f);
            col.y = std::clamp(col.y, 0.05f, 1.0f);
            col.z = std::clamp(col.z, 0.05f, 1.0f);

            m.vertices.push_back(Vertex{
                {x, y, z},
                {0, 0, 0},
                {static_cast<float>(gx) / static_cast<float>(N), static_cast<float>(gz) / static_cast<float>(N)},
                {col.x, col.y, col.z, 1.0f}
            });
        }
    }

    int stride = N + 1;
    for (int gz = 0; gz < N; ++gz) {
        for (int gx = 0; gx < N; ++gx) {
            uint32_t i0 = static_cast<uint32_t>(gz * stride + gx);
            uint32_t i1 = i0 + 1;
            uint32_t i2 = i0 + static_cast<uint32_t>(stride);
            uint32_t i3 = i2 + 1;
            m.indices.push_back(i0);
            m.indices.push_back(i2);
            m.indices.push_back(i1);
            m.indices.push_back(i1);
            m.indices.push_back(i2);
            m.indices.push_back(i3);
        }
    }

    m.RecalculateFlatNormalsIfZero();
    m.RecalculateBounds();
    return m;
}

} // namespace zre
