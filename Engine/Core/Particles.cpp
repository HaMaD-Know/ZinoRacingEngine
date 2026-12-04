#include "Core/Particles.hpp"

#include <algorithm>
#include <cmath>

namespace zre {

ParticleEmitterConfig ParticleEmitterConfig::FromPreset(const std::string& name) {
    ParticleEmitterConfig c;
    c.preset = name;
    c.enabled = true;
    if (name == "Exhaust Flame") {
        c.emitRate = 55.0f; c.lifetimeSec = 0.28f; c.startSize = 0.22f; c.endSize = 0.05f;
        c.startColor[0] = 1.0f; c.startColor[1] = 0.52f; c.startColor[2] = 0.12f; c.startColor[3] = 0.90f;
        c.endColor[0] = 0.95f; c.endColor[1] = 0.18f; c.endColor[2] = 0.05f; c.endColor[3] = 0.0f;
        c.gravity = 0.2f; c.spread = 0.8f;
    } else if (name == "Sparks") {
        c.emitRate = 48.0f; c.lifetimeSec = 0.55f; c.startSize = 0.11f; c.endSize = 0.04f;
        c.startColor[0] = 1.0f; c.startColor[1] = 0.86f; c.startColor[2] = 0.35f; c.startColor[3] = 1.0f;
        c.endColor[0] = 1.0f; c.endColor[1] = 0.35f; c.endColor[2] = 0.05f; c.endColor[3] = 0.0f;
        c.gravity = -9.8f; c.spread = 5.5f;
    } else if (name == "Dust") {
        c.emitRate = 30.0f; c.lifetimeSec = 1.35f; c.startSize = 0.42f; c.endSize = 1.6f;
        c.startColor[0] = 0.68f; c.startColor[1] = 0.56f; c.startColor[2] = 0.42f; c.startColor[3] = 0.45f;
        c.endColor[0] = 0.72f; c.endColor[1] = 0.64f; c.endColor[2] = 0.52f; c.endColor[3] = 0.0f;
        c.gravity = 0.45f; c.spread = 2.2f;
    } else if (name == "Rain") {
        c.emitRate = 180.0f; c.lifetimeSec = 0.75f; c.startSize = 0.10f; c.endSize = 0.08f;
        c.startColor[0] = 0.72f; c.startColor[1] = 0.82f; c.startColor[2] = 0.95f; c.startColor[3] = 0.55f;
        c.endColor[0] = 0.72f; c.endColor[1] = 0.82f; c.endColor[2] = 0.95f; c.endColor[3] = 0.0f;
        c.gravity = -18.0f; c.spread = 12.0f;
    } else if (name == "Confetti") {
        c.emitRate = 75.0f; c.lifetimeSec = 2.2f; c.startSize = 0.22f; c.endSize = 0.20f;
        c.startColor[0] = 0.96f; c.startColor[1] = 0.25f; c.startColor[2] = 0.35f; c.startColor[3] = 0.95f;
        c.endColor[0] = 0.20f; c.endColor[1] = 0.78f; c.endColor[2] = 0.95f; c.endColor[3] = 0.0f;
        c.gravity = -3.2f; c.spread = 4.5f;
    } else {
        c.preset = "Tire Smoke";
        c.emitRate = 38.0f; c.lifetimeSec = 1.15f; c.startSize = 0.36f; c.endSize = 1.35f;
        c.startColor[0] = 0.86f; c.startColor[1] = 0.88f; c.startColor[2] = 0.90f; c.startColor[3] = 0.52f;
        c.endColor[0] = 0.92f; c.endColor[1] = 0.94f; c.endColor[2] = 0.96f; c.endColor[3] = 0.0f;
        c.gravity = 0.75f; c.spread = 1.6f;
    }
    return c;
}

JsonValue ParticleEmitterConfig::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["preset"] = preset;
    j["enabled"] = enabled;
    j["emitRate"] = emitRate;
    j["lifetimeSec"] = lifetimeSec;
    j["startSize"] = startSize;
    j["endSize"] = endSize;
    j["gravity"] = gravity;
    j["spread"] = spread;
    JsonValue sc = JsonValue::MakeArray();
    JsonValue ec = JsonValue::MakeArray();
    for (int i = 0; i < 4; ++i) {
        sc.PushBack(startColor[i]);
        ec.PushBack(endColor[i]);
    }
    j["startColor"] = std::move(sc);
    j["endColor"] = std::move(ec);
    return j;
}

bool ParticleEmitterConfig::FromJson(const JsonValue& j) {
    if (!j.IsObject()) return false;
    preset = j.Get("preset").AsString("Tire Smoke");
    enabled = j.Get("enabled").AsBool(true);
    emitRate = std::clamp(j.Get("emitRate").AsFloat(38.0f), 1.0f, 400.0f);
    lifetimeSec = std::clamp(j.Get("lifetimeSec").AsFloat(1.1f), 0.1f, 5.0f);
    startSize = std::clamp(j.Get("startSize").AsFloat(0.35f), 0.02f, 4.0f);
    endSize = std::clamp(j.Get("endSize").AsFloat(1.25f), 0.02f, 6.0f);
    gravity = std::clamp(j.Get("gravity").AsFloat(0.65f), -30.0f, 20.0f);
    spread = std::clamp(j.Get("spread").AsFloat(1.6f), 0.0f, 20.0f);
    const auto& sc = j.Get("startColor").AsArray();
    const auto& ec = j.Get("endColor").AsArray();
    if (sc.size() >= 4) for (int i = 0; i < 4; ++i) startColor[i] = sc[i].AsFloat(1.0f);
    if (ec.size() >= 4) for (int i = 0; i < 4; ++i) endColor[i] = ec[i].AsFloat(0.0f);
    return true;
}

float ParticleSystem::Rand01() {
    rngState_ = rngState_ * 1664525u + 1013904223u;
    return static_cast<float>(rngState_ & 0xFFFFu) / 65535.0f;
}

float ParticleSystem::RandSigned() {
    return Rand01() * 2.0f - 1.0f;
}

void ParticleSystem::Clear() {
    particles_.clear();
    renderInstances_.clear();
    emitAccumulator_ = 0.0f;
}

void ParticleSystem::EmitBurst(const Vec3& origin, const Vec3& baseVel, int count, const ParticleEmitterConfig& cfg) {
    if (!cfg.enabled || count <= 0) return;
    for (int i = 0; i < count; ++i) {
        if (particles_.size() >= kMaxParticles) {
            particles_.erase(particles_.begin());
        }
        ParticleSim p;
        p.pos = origin + Vec3{RandSigned() * 0.25f, Rand01() * 0.15f, RandSigned() * 0.25f};
        p.vel = baseVel + Vec3{RandSigned() * cfg.spread, (0.4f + Rand01()) * cfg.spread * 0.5f, RandSigned() * cfg.spread};
        p.age = 0.0f;
        p.maxAge = cfg.lifetimeSec * (0.8f + Rand01() * 0.4f);
        p.startSize = cfg.startSize;
        p.endSize = cfg.endSize;
        for (int k = 0; k < 4; ++k) {
            p.startCol[k] = cfg.startColor[k];
            p.endCol[k] = cfg.endColor[k];
        }
        p.gravity = cfg.gravity;
        particles_.push_back(p);
    }
}

void ParticleSystem::EmitContinuous(const Vec3& origin, const Vec3& baseVel, float dt, float intensityScale) {
    if (!config_.enabled) return;
    emitAccumulator_ += config_.emitRate * std::max(intensityScale, 0.0f) * dt;
    int toEmit = static_cast<int>(emitAccumulator_);
    if (toEmit > 0) {
        emitAccumulator_ -= static_cast<float>(toEmit);
        EmitBurst(origin, baseVel, std::min(toEmit, 32), config_);
    }
}

void ParticleSystem::Step(float dt) {
    float stepDt = std::clamp(dt, 0.0f, 0.1f);
    renderInstances_.clear();
    renderInstances_.reserve(particles_.size());

    size_t writeIdx = 0;
    for (size_t i = 0; i < particles_.size(); ++i) {
        ParticleSim p = particles_[i];
        p.age += stepDt;
        if (p.age >= p.maxAge) continue;

        p.vel.y += p.gravity * stepDt;
        p.vel *= std::exp(-1.4f * stepDt);
        p.pos += p.vel * stepDt;
        particles_[writeIdx++] = p;

        float t = std::clamp(p.age / std::max(p.maxAge, 1e-4f), 0.0f, 1.0f);
        ParticleInstance inst;
        inst.pos[0] = p.pos.x;
        inst.pos[1] = p.pos.y;
        inst.pos[2] = p.pos.z;
        inst.size = p.startSize + (p.endSize - p.startSize) * t;
        for (int k = 0; k < 4; ++k) {
            inst.color[k] = p.startCol[k] + (p.endCol[k] - p.startCol[k]) * t;
        }
        renderInstances_.push_back(inst);
    }
    particles_.resize(writeIdx);
}

} // namespace zre
