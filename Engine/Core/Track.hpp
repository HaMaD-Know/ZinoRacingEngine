#pragma once

#include "Core/Json.hpp"
#include "Core/Math.hpp"
#include "Core/Mesh.hpp"

#include <string>
#include <vector>

namespace zre {

struct TrackControlPoint {
    Vec3 position{0.0f, 0.0f, 0.0f};
    float width = 14.0f;
    float bankingDeg = 0.0f;
    std::string surfaceType = "Asphalt"; // Asphalt, WetAsphalt, Dirt, Gravel
};

struct TrackSample {
    Vec3 position;
    Vec3 tangent;
    Vec3 right;
    Vec3 up;
    float width = 14.0f;
    float bankingDeg = 0.0f;
    float distanceAlongTrack = 0.0f;
    std::string surfaceType = "Asphalt";
};

struct CheckpointGate {
    int index = 0;
    Vec3 center;
    Vec3 forward;
    float width = 14.0f;
    float distanceAlongTrack = 0.0f;
};

struct TrackValidationResult {
    bool valid = true;
    float lengthMeters = 0.0f;
    int checkpointCount = 0;
    std::vector<std::string> warnings;
    std::vector<std::string> errors;
    std::string ToJson() const;
};

struct TrackDefinition {
    std::string name = "Grand Prix Circuit";
    std::string preset = "Grand Prix Circuit";
    bool closedLoop = true;
    float barrierHeight = 1.15f;
    int checkpointsPerLap = 8;
    std::vector<TrackControlPoint> controlPoints;

    static TrackDefinition FromPreset(const std::string& presetName);
    JsonValue ToJson() const;
    bool FromJson(const JsonValue& j);
};

class TrackBuilder {
public:
    static std::vector<TrackSample> SampleTrack(const TrackDefinition& def, int samplesPerSegment = 14);
    static float TotalLength(const std::vector<TrackSample>& samples, bool closedLoop);
    static TrackSample SampleAtDistance(const std::vector<TrackSample>& samples, bool closedLoop, float dist);
    static std::vector<CheckpointGate> BuildCheckpoints(const TrackDefinition& def, const std::vector<TrackSample>& samples);
    static MeshData GenerateTrackMesh(const TrackDefinition& def);
    static TrackValidationResult Validate(const TrackDefinition& def);
    static float DistanceToTrackXZ(const std::vector<TrackSample>& samples,
                                   const Vec3& pos,
                                   TrackSample* outNearest = nullptr);
};

} // namespace zre
