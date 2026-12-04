#include "Core/Track.hpp"

#include <algorithm>
#include <cmath>
#include <limits>

namespace zre {

std::string TrackValidationResult::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["valid"] = valid;
    j["lengthMeters"] = lengthMeters;
    j["checkpointCount"] = checkpointCount;
    JsonValue w = JsonValue::MakeArray();
    for (const auto& s : warnings) w.PushBack(s);
    j["warnings"] = std::move(w);
    JsonValue e = JsonValue::MakeArray();
    for (const auto& s : errors) e.PushBack(s);
    j["errors"] = std::move(e);
    return j.Dump(0);
}

TrackDefinition TrackDefinition::FromPreset(const std::string& presetName) {
    TrackDefinition d;
    d.preset = presetName;
    d.name = presetName;

    if (presetName == "Oval Speedway") {
        d.closedLoop = true;
        d.checkpointsPerLap = 6;
        d.controlPoints = {
            {{  0.0f, 0.0f, -45.0f}, 18.0f, 4.0f, "Asphalt"},
            {{ 42.0f, 0.0f, -35.0f}, 18.0f, 12.0f, "Asphalt"},
            {{ 56.0f, 0.0f,   0.0f}, 18.0f, 14.0f, "Asphalt"},
            {{ 42.0f, 0.0f,  35.0f}, 18.0f, 12.0f, "Asphalt"},
            {{  0.0f, 0.0f,  45.0f}, 18.0f, 4.0f, "Asphalt"},
            {{-42.0f, 0.0f,  35.0f}, 18.0f, 12.0f, "Asphalt"},
            {{-56.0f, 0.0f,   0.0f}, 18.0f, 14.0f, "Asphalt"},
            {{-42.0f, 0.0f, -35.0f}, 18.0f, 12.0f, "Asphalt"}
        };
    } else if (presetName == "Drift Touge") {
        d.closedLoop = false;
        d.checkpointsPerLap = 6;
        d.controlPoints = {
            {{  0.0f, 0.0f,  0.0f}, 13.0f, 0.0f, "Asphalt"},
            {{  0.0f, 0.3f, 34.0f}, 13.0f, 2.0f, "Asphalt"},
            {{ 26.0f, 1.4f, 62.0f}, 13.0f, -5.0f, "Asphalt"},
            {{ -8.0f, 2.6f, 94.0f}, 13.0f, 6.0f, "Asphalt"},
            {{ 32.0f, 3.8f, 128.0f}, 13.0f, -6.0f, "Asphalt"},
            {{  6.0f, 4.5f, 166.0f}, 14.0f, 0.0f, "Asphalt"}
        };
    } else if (presetName == "Drag Strip") {
        d.closedLoop = false;
        d.checkpointsPerLap = 4;
        d.controlPoints = {
            {{0.0f, 0.0f,  -10.0f}, 16.0f, 0.0f, "Asphalt"},
            {{0.0f, 0.0f,   65.0f}, 16.0f, 0.0f, "Asphalt"},
            {{0.0f, 0.0f,  150.0f}, 16.0f, 0.0f, "Asphalt"},
            {{0.0f, 0.0f,  235.0f}, 16.0f, 0.0f, "Asphalt"}
        };
    } else if (presetName == "Kart Circuit") {
        d.closedLoop = true;
        d.checkpointsPerLap = 8;
        d.controlPoints = {
            {{  0.0f, 0.0f, -24.0f}, 10.5f, 0.0f, "Asphalt"},
            {{ 24.0f, 0.0f, -24.0f}, 10.5f, 2.0f, "Asphalt"},
            {{ 34.0f, 0.4f,  -4.0f}, 10.5f, 3.0f, "Asphalt"},
            {{ 14.0f, 0.8f,  14.0f}, 10.5f, -3.0f, "Asphalt"},
            {{ 28.0f, 0.6f,  32.0f}, 10.5f, 4.0f, "Asphalt"},
            {{-10.0f, 0.0f,  34.0f}, 10.5f, 2.0f, "Asphalt"},
            {{-32.0f, 0.0f,  10.0f}, 10.5f, 3.0f, "Asphalt"},
            {{-24.0f, 0.0f, -18.0f}, 10.5f, 1.0f, "Asphalt"}
        };
    } else {
        // Grand Prix Circuit
        d.preset = "Grand Prix Circuit";
        d.name = "Grand Prix Circuit";
        d.closedLoop = true;
        d.checkpointsPerLap = 8;
        d.controlPoints = {
            {{  0.0f, 0.0f, -48.0f}, 15.0f, 0.0f, "Asphalt"},
            {{ 42.0f, 0.0f, -48.0f}, 15.0f, 3.0f, "Asphalt"},
            {{ 64.0f, 1.2f, -18.0f}, 14.5f, 6.0f, "Asphalt"},
            {{ 44.0f, 2.2f,  16.0f}, 14.0f, -4.0f, "Asphalt"},
            {{ 56.0f, 1.4f,  48.0f}, 14.5f, 5.0f, "Asphalt"},
            {{  6.0f, 0.2f,  60.0f}, 15.0f, 2.0f, "Asphalt"},
            {{-46.0f, 0.5f,  36.0f}, 14.5f, 5.0f, "Asphalt"},
            {{-52.0f, 0.0f, -14.0f}, 15.0f, 3.0f, "Asphalt"}
        };
    }
    return d;
}

JsonValue TrackDefinition::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["name"] = name;
    j["preset"] = preset;
    j["closedLoop"] = closedLoop;
    j["barrierHeight"] = barrierHeight;
    j["checkpointsPerLap"] = checkpointsPerLap;
    JsonValue arr = JsonValue::MakeArray();
    for (const auto& cp : controlPoints) {
        JsonValue p = JsonValue::MakeObject();
        JsonValue pos = JsonValue::MakeArray();
        pos.PushBack(cp.position.x);
        pos.PushBack(cp.position.y);
        pos.PushBack(cp.position.z);
        p["position"] = std::move(pos);
        p["width"] = cp.width;
        p["bankingDeg"] = cp.bankingDeg;
        p["surfaceType"] = cp.surfaceType;
        arr.PushBack(std::move(p));
    }
    j["controlPoints"] = std::move(arr);
    return j;
}

bool TrackDefinition::FromJson(const JsonValue& j) {
    if (!j.IsObject()) return false;
    name = j.Get("name").AsString("Grand Prix Circuit");
    preset = j.Get("preset").AsString("Grand Prix Circuit");
    closedLoop = j.Get("closedLoop").AsBool(true);
    barrierHeight = j.Get("barrierHeight").AsFloat(1.15f);
    checkpointsPerLap = std::max(2, j.Get("checkpointsPerLap").AsInt(8));
    controlPoints.clear();
    for (const auto& pj : j.Get("controlPoints").AsArray()) {
        TrackControlPoint cp;
        const auto& pos = pj.Get("position").AsArray();
        if (pos.size() >= 3) {
            cp.position = {pos[0].AsFloat(), pos[1].AsFloat(), pos[2].AsFloat()};
        }
        cp.width = pj.Get("width").AsFloat(14.0f);
        cp.bankingDeg = pj.Get("bankingDeg").AsFloat(0.0f);
        cp.surfaceType = pj.Get("surfaceType").AsString("Asphalt");
        controlPoints.push_back(std::move(cp));
    }
    return !controlPoints.empty();
}

static Vec3 CatmullRom(const Vec3& p0, const Vec3& p1, const Vec3& p2, const Vec3& p3, float t) {
    float t2 = t * t;
    float t3 = t2 * t;
    return 0.5f * ((2.0f * p1) +
                   (-p0 + p2) * t +
                   (2.0f * p0 - 5.0f * p1 + 4.0f * p2 - p3) * t2 +
                   (-p0 + 3.0f * p1 - 3.0f * p2 + p3) * t3);
}

static float CatmullRomScalar(float p0, float p1, float p2, float p3, float t) {
    float t2 = t * t;
    float t3 = t2 * t;
    return 0.5f * ((2.0f * p1) +
                   (-p0 + p2) * t +
                   (2.0f * p0 - 5.0f * p1 + 4.0f * p2 - p3) * t2 +
                   (-p0 + 3.0f * p1 - 3.0f * p2 + p3) * t3);
}

std::vector<TrackSample> TrackBuilder::SampleTrack(const TrackDefinition& def, int samplesPerSegment) {
    std::vector<TrackSample> samples;
    int n = static_cast<int>(def.controlPoints.size());
    if (n < 2) return samples;

    int segCount = def.closedLoop ? n : (n - 1);
    auto getPt = [&](int idx) -> const TrackControlPoint& {
        if (def.closedLoop) {
            int m = ((idx % n) + n) % n;
            return def.controlPoints[m];
        }
        return def.controlPoints[std::clamp(idx, 0, n - 1)];
    };

    for (int s = 0; s < segCount; ++s) {
        const auto& p0 = getPt(s - 1);
        const auto& p1 = getPt(s);
        const auto& p2 = getPt(s + 1);
        const auto& p3 = getPt(s + 2);

        int steps = (s == segCount - 1 && !def.closedLoop) ? samplesPerSegment + 1 : samplesPerSegment;
        for (int i = 0; i < steps; ++i) {
            float t = static_cast<float>(i) / static_cast<float>(samplesPerSegment);
            TrackSample ts;
            ts.position = CatmullRom(p0.position, p1.position, p2.position, p3.position, t);
            ts.width = std::clamp(CatmullRomScalar(p0.width, p1.width, p2.width, p3.width, t), 5.0f, 40.0f);
            ts.bankingDeg = std::clamp(CatmullRomScalar(p0.bankingDeg, p1.bankingDeg, p2.bankingDeg, p3.bankingDeg, t), -30.0f, 30.0f);
            ts.surfaceType = (t < 0.5f) ? p1.surfaceType : p2.surfaceType;
            samples.push_back(std::move(ts));
        }
    }

    int count = static_cast<int>(samples.size());
    if (count < 2) return samples;

    float accum = 0.0f;
    for (int i = 0; i < count; ++i) {
        int nextIdx = def.closedLoop ? ((i + 1) % count) : std::min(i + 1, count - 1);
        int prevIdx = def.closedLoop ? ((i - 1 + count) % count) : std::max(i - 1, 0);
        Vec3 tang = Normalize(samples[nextIdx].position - samples[prevIdx].position);
        if (LengthSq(tang) < 1e-6f) tang = {0, 0, 1};
        samples[i].tangent = tang;

        Vec3 flatRight = Normalize(Cross(tang, {0.0f, 1.0f, 0.0f}));
        if (LengthSq(flatRight) < 1e-6f) flatRight = {1, 0, 0};
        Vec3 baseUp = Normalize(Cross(flatRight, tang));

        float bankRad = samples[i].bankingDeg * kDegToRad;
        float cb = std::cos(bankRad), sb = std::sin(bankRad);
        samples[i].right = Normalize(flatRight * cb + baseUp * sb);
        samples[i].up = Normalize(Cross(samples[i].right, tang));

        if (i > 0) {
            accum += Length(samples[i].position - samples[i - 1].position);
        }
        samples[i].distanceAlongTrack = accum;
    }

    return samples;
}

float TrackBuilder::TotalLength(const std::vector<TrackSample>& samples, bool closedLoop) {
    if (samples.size() < 2) return 0.0f;
    float len = samples.back().distanceAlongTrack;
    if (closedLoop) {
        len += Length(samples.front().position - samples.back().position);
    }
    return len;
}

TrackSample TrackBuilder::SampleAtDistance(const std::vector<TrackSample>& samples, bool closedLoop, float dist) {
    if (samples.empty()) return TrackSample{};
    if (samples.size() == 1) return samples.front();

    float total = TotalLength(samples, closedLoop);
    if (total < 1e-4f) return samples.front();

    float d = closedLoop ? std::fmod(std::fmod(dist, total) + total, total) : std::clamp(dist, 0.0f, total);
    for (size_t i = 0; i < samples.size(); ++i) {
        size_t next = (i + 1) % samples.size();
        if (!closedLoop && i + 1 >= samples.size()) return samples.back();
        float d0 = samples[i].distanceAlongTrack;
        float d1 = (next == 0) ? total : samples[next].distanceAlongTrack;
        if (d >= d0 && d <= d1) {
            float span = std::max(d1 - d0, 1e-4f);
            float t = std::clamp((d - d0) / span, 0.0f, 1.0f);
            TrackSample out = samples[i];
            out.position = Lerp(samples[i].position, samples[next].position, t);
            out.tangent = Normalize(Lerp(samples[i].tangent, samples[next].tangent, t));
            out.right = Normalize(Lerp(samples[i].right, samples[next].right, t));
            out.up = Normalize(Lerp(samples[i].up, samples[next].up, t));
            out.width = samples[i].width + (samples[next].width - samples[i].width) * t;
            out.distanceAlongTrack = d;
            return out;
        }
    }
    return samples.front();
}

std::vector<CheckpointGate> TrackBuilder::BuildCheckpoints(const TrackDefinition& def, const std::vector<TrackSample>& samples) {
    std::vector<CheckpointGate> gates;
    float total = TotalLength(samples, def.closedLoop);
    if (total < 1.0f || def.checkpointsPerLap < 2) return gates;

    int count = def.checkpointsPerLap;
    for (int i = 0; i < count; ++i) {
        float frac = def.closedLoop
            ? (static_cast<float>(i) / static_cast<float>(count))
            : (static_cast<float>(i) / static_cast<float>(count - 1));
        float dist = frac * total;
        TrackSample ts = SampleAtDistance(samples, def.closedLoop, dist);
        CheckpointGate g;
        g.index = i;
        g.center = ts.position;
        g.forward = ts.tangent;
        g.width = ts.width;
        g.distanceAlongTrack = dist;
        gates.push_back(std::move(g));
    }
    return gates;
}

static void AddQuad(MeshData& m, const Vec3& a, const Vec3& b, const Vec3& c, const Vec3& d,
                    const Vec3& n, const Vec4& col, float u0 = 0, float u1 = 1, float v0 = 0, float v1 = 1) {
    uint32_t base = static_cast<uint32_t>(m.vertices.size());
    m.vertices.push_back(Vertex{{a.x, a.y, a.z}, {n.x, n.y, n.z}, {u0, v0}, {col.x, col.y, col.z, col.w}});
    m.vertices.push_back(Vertex{{b.x, b.y, b.z}, {n.x, n.y, n.z}, {u1, v0}, {col.x, col.y, col.z, col.w}});
    m.vertices.push_back(Vertex{{c.x, c.y, c.z}, {n.x, n.y, n.z}, {u1, v1}, {col.x, col.y, col.z, col.w}});
    m.vertices.push_back(Vertex{{d.x, d.y, d.z}, {n.x, n.y, n.z}, {u0, v1}, {col.x, col.y, col.z, col.w}});
    m.indices.push_back(base + 0);
    m.indices.push_back(base + 1);
    m.indices.push_back(base + 2);
    m.indices.push_back(base + 0);
    m.indices.push_back(base + 2);
    m.indices.push_back(base + 3);
}

MeshData TrackBuilder::GenerateTrackMesh(const TrackDefinition& def) {
    MeshData m;
    m.key = "track:active";
    m.name = def.name;

    auto samples = SampleTrack(def, 14);
    int count = static_cast<int>(samples.size());
    if (count < 2) return m;

    int segs = def.closedLoop ? count : (count - 1);
    for (int i = 0; i < segs; ++i) {
        const auto& s0 = samples[i];
        const auto& s1 = samples[(i + 1) % count];

        float hw0 = s0.width * 0.5f;
        float hw1 = s1.width * 0.5f;
        float curbW = 0.75f;
        float wallOff = 0.9f;

        Vec4 roadCol{0.19f, 0.20f, 0.22f, 1.0f};
        if (s0.surfaceType == "Dirt") roadCol = {0.42f, 0.31f, 0.21f, 1.0f};
        else if (s0.surfaceType == "Gravel") roadCol = {0.36f, 0.35f, 0.33f, 1.0f};
        else if (s0.surfaceType == "WetAsphalt") roadCol = {0.13f, 0.14f, 0.17f, 1.0f};

        Vec3 L0 = s0.position - s0.right * hw0;
        Vec3 R0 = s0.position + s0.right * hw0;
        Vec3 L1 = s1.position - s1.right * hw1;
        Vec3 R1 = s1.position + s1.right * hw1;

        Vec3 avgUp = Normalize(s0.up + s1.up);
        AddQuad(m, L0, R0, R1, L1, avgUp, roadCol);

        // Curbs (alternating red/white)
        Vec4 curbCol = ((i / 2) % 2 == 0) ? Vec4{0.88f, 0.16f, 0.18f, 1.0f} : Vec4{0.94f, 0.95f, 0.97f, 1.0f};
        Vec3 cL0 = s0.position - s0.right * (hw0 + curbW) + s0.up * 0.04f;
        Vec3 cL1 = s1.position - s1.right * (hw1 + curbW) + s1.up * 0.04f;
        AddQuad(m, cL0, L0 + s0.up * 0.02f, L1 + s1.up * 0.02f, cL1, avgUp, curbCol);

        Vec3 cR0 = s0.position + s0.right * (hw0 + curbW) + s0.up * 0.04f;
        Vec3 cR1 = s1.position + s1.right * (hw1 + curbW) + s1.up * 0.04f;
        AddQuad(m, R0 + s0.up * 0.02f, cR0, cR1, R1 + s1.up * 0.02f, avgUp, curbCol);

        // Safety Barriers (inner faces visible from track)
        if (def.barrierHeight > 0.05f) {
            Vec4 wallCol = (i % 6 == 0) ? Vec4{0.85f, 0.18f, 0.20f, 1.0f} : Vec4{0.76f, 0.78f, 0.82f, 1.0f};
            Vec3 wLB0 = s0.position - s0.right * (hw0 + wallOff);
            Vec3 wLB1 = s1.position - s1.right * (hw1 + wallOff);
            Vec3 wLT0 = wLB0 + s0.up * def.barrierHeight;
            Vec3 wLT1 = wLB1 + s1.up * def.barrierHeight;
            AddQuad(m, wLB0, wLB1, wLT1, wLT0, Normalize(s0.right + s1.right), wallCol);

            Vec3 wRB0 = s0.position + s0.right * (hw0 + wallOff);
            Vec3 wRB1 = s1.position + s1.right * (hw1 + wallOff);
            Vec3 wRT0 = wRB0 + s0.up * def.barrierHeight;
            Vec3 wRT1 = wRB1 + s1.up * def.barrierHeight;
            AddQuad(m, wRB1, wRB0, wRT0, wRT1, -Normalize(s0.right + s1.right), wallCol);
        }
    }

    // Start/Finish checkered bar at sample 0
    {
        const auto& s0 = samples[0];
        int checks = 10;
        float w = s0.width - 0.6f;
        float cw = w / static_cast<float>(checks);
        for (int c = 0; c < checks; ++c) {
            float x0 = -w * 0.5f + static_cast<float>(c) * cw;
            float x1 = x0 + cw;
            Vec4 col0 = (c % 2 == 0) ? Vec4{0.96f, 0.96f, 0.98f, 1.0f} : Vec4{0.08f, 0.08f, 0.10f, 1.0f};
            Vec3 a = s0.position + s0.right * x0 - s0.tangent * 0.7f + s0.up * 0.03f;
            Vec3 b = s0.position + s0.right * x1 - s0.tangent * 0.7f + s0.up * 0.03f;
            Vec3 cPt = s0.position + s0.right * x1 + s0.tangent * 0.7f + s0.up * 0.03f;
            Vec3 dPt = s0.position + s0.right * x0 + s0.tangent * 0.7f + s0.up * 0.03f;
            AddQuad(m, a, b, cPt, dPt, s0.up, col0);
        }
    }

    m.RecalculateBounds();
    return m;
}

TrackValidationResult TrackBuilder::Validate(const TrackDefinition& def) {
    TrackValidationResult res;
    if (def.closedLoop && def.controlPoints.size() < 4) {
        res.valid = false;
        res.errors.push_back("Closed circuit requires at least 4 control points.");
    } else if (!def.closedLoop && def.controlPoints.size() < 2) {
        res.valid = false;
        res.errors.push_back("Point-to-point track requires at least 2 control points.");
    }

    auto samples = SampleTrack(def, 14);
    res.lengthMeters = TotalLength(samples, def.closedLoop);
    auto gates = BuildCheckpoints(def, samples);
    res.checkpointCount = static_cast<int>(gates.size());

    if (res.lengthMeters < 40.0f) {
        res.valid = false;
        res.errors.push_back("Track length is below 40m minimum (" + std::to_string(static_cast<int>(res.lengthMeters)) + "m).");
    }
    if (res.checkpointCount < 2) {
        res.valid = false;
        res.errors.push_back("At least 2 checkpoints are required.");
    }

    for (size_t i = 0; i < def.controlPoints.size(); ++i) {
        if (def.controlPoints[i].width < 6.0f) {
            res.warnings.push_back("Control point " + std::to_string(i + 1) + " is narrower than 6m.");
        }
    }

    // Check for self-intersections between non-adjacent spline samples
    int count = static_cast<int>(samples.size());
    for (int i = 0; i < count; i += 2) {
        for (int j = i + 8; j < count; j += 2) {
            if (def.closedLoop && (count - (j - i)) < 8) continue;
            float distXZ = std::hypot(samples[i].position.x - samples[j].position.x,
                                      samples[i].position.z - samples[j].position.z);
            float heightDiff = std::abs(samples[i].position.y - samples[j].position.y);
            float minClear = (samples[i].width + samples[j].width) * 0.42f;
            if (distXZ < minClear && heightDiff < 3.0f) {
                res.warnings.push_back("Track segments overlap near distance " +
                                       std::to_string(static_cast<int>(samples[i].distanceAlongTrack)) + "m.");
                break;
            }
        }
        if (res.warnings.size() >= 3) break;
    }

    return res;
}

float TrackBuilder::DistanceToTrackXZ(const std::vector<TrackSample>& samples,
                                      const Vec3& pos,
                                      TrackSample* outNearest) {
    float bestDist = std::numeric_limits<float>::max();
    for (const auto& s : samples) {
        float dx = pos.x - s.position.x;
        float dz = pos.z - s.position.z;
        float d = std::sqrt(dx * dx + dz * dz);
        if (d < bestDist) {
            bestDist = d;
            if (outNearest) *outNearest = s;
        }
    }
    return bestDist;
}

} // namespace zre
