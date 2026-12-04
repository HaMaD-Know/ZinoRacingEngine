#pragma once

#include "Core/Json.hpp"
#include "Core/Math.hpp"

#include <cstdint>
#include <string>
#include <vector>

namespace zre {

struct ParticleEmitterConfig {
    std::string preset = "Tire Smoke"; // Tire Smoke, Exhaust Flame, Sparks, Dust, Rain, Confetti
    bool enabled = true;
    float emitRate = 36.0f;
    float lifetimeSec = 1.1f;
    float startSize = 0.35f;
    float endSize = 1.25f;
    float startColor[4] = {0.86f, 0.88f, 0.90f, 0.55f};
    float endColor[4] = {0.92f, 0.94f, 0.96f, 0.0f};
    float gravity = 0.65f;
    float spread = 1.6f;

    static ParticleEmitterConfig FromPreset(const std::string& name);
    JsonValue ToJson() const;
    bool FromJson(const JsonValue& j);
};

// Exact 32-byte tightly packed GPU instance matching Metal ParticleInstance
struct ParticleInstance {
    float pos[3];
    float size;
    float color[4];
};
static_assert(sizeof(ParticleInstance) == 32, "ParticleInstance must be 32 bytes");

struct ParticleSim {
    Vec3 pos;
    Vec3 vel;
    float age = 0.0f;
    float maxAge = 1.0f;
    float startSize = 0.35f;
    float endSize = 1.2f;
    float startCol[4] = {1, 1, 1, 1};
    float endCol[4] = {1, 1, 1, 0};
    float gravity = 0.5f;
};

class ParticleSystem {
public:
    static constexpr size_t kMaxParticles = 1500;

    void SetConfig(const ParticleEmitterConfig& cfg) { config_ = cfg; }
    const ParticleEmitterConfig& GetConfig() const { return config_; }

    void Clear();
    void EmitBurst(const Vec3& origin, const Vec3& baseVel, int count, const ParticleEmitterConfig& overrideCfg);
    void EmitContinuous(const Vec3& origin, const Vec3& baseVel, float dt, float intensityScale = 1.0f);
    void Step(float dt);

    const std::vector<ParticleInstance>& GetRenderInstances() const { return renderInstances_; }
    size_t ActiveCount() const { return particles_.size(); }

private:
    ParticleEmitterConfig config_ = ParticleEmitterConfig::FromPreset("Tire Smoke");
    std::vector<ParticleSim> particles_;
    std::vector<ParticleInstance> renderInstances_;
    float emitAccumulator_ = 0.0f;
    uint32_t rngState_ = 0x9E3779B9u;

    float Rand01();
    float RandSigned();
};

} // namespace zre
