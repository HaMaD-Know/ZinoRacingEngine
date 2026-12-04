#include "Core/RaceManager.hpp"

#include <algorithm>
#include <cmath>
#include <numeric>

namespace zre {

JsonValue RaceConfig::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["mode"] = mode;
    j["totalLaps"] = totalLaps;
    j["aiCount"] = aiCount;
    j["aiDifficulty"] = aiDifficulty;
    j["countdownSec"] = countdownSec;
    return j;
}

bool RaceConfig::FromJson(const JsonValue& j) {
    if (!j.IsObject()) return false;
    mode = j.Get("mode").AsString("Circuit Race");
    totalLaps = std::clamp(j.Get("totalLaps").AsInt(3), 1, 10);
    aiCount = std::clamp(j.Get("aiCount").AsInt(2), 0, 3);
    aiDifficulty = std::clamp(j.Get("aiDifficulty").AsFloat(0.80f), 0.35f, 1.0f);
    countdownSec = std::clamp(j.Get("countdownSec").AsFloat(3.0f), 0.0f, 5.0f);
    return true;
}

static const char* RaceStateToStr(RaceState st) {
    switch (st) {
        case RaceState::Setup: return "Setup";
        case RaceState::Grid: return "Grid";
        case RaceState::Countdown: return "Countdown";
        case RaceState::Running: return "Running";
        case RaceState::Paused: return "Paused";
        case RaceState::Finished: return "Finished";
        case RaceState::Results: return "Results";
    }
    return "Setup";
}

bool RaceManager::StartSession(Scene& scene,
                               const TrackDefinition& track,
                               const TerrainConfig& terrain,
                               EnvironmentSettings& env,
                               BlockVM& blockVM,
                               ParticleSystem& particles,
                               Logger& logger) {
    if (playing_) return true;
    editorSnapshot_ = scene.ToJson();
    playing_ = true;
    paused_ = false;
    replaying_ = false;
    replayFrames_.clear();
    replayRecordAccum_ = 0.0f;
    replayTimeSec_ = 0.0f;
    particles.Clear();
    accumulator_ = 0.0f;
    raceClockSec_ = 0.0f;
    boostTimerSec_ = 0.0f;
    boostMultiplier_ = 1.0f;
    highSpeedTriggered_ = false;
    playerInput_ = VehicleInput{};
    pendingAudioCues_.clear();
    pendingToasts_.clear();
    racers_.clear();

    blockVM.ResetRuntimeVariables();

    trackSamples_ = TrackBuilder::SampleTrack(track, 14);
    trackClosedLoop_ = track.closedLoop;
    trackTotalLength_ = TrackBuilder::TotalLength(trackSamples_, trackClosedLoop_);
    checkpoints_ = TrackBuilder::BuildCheckpoints(track, trackSamples_);

    // Locate player car
    uint64_t playerId = 0;
    for (const auto& e : scene.GetEntities()) {
        if (e.vehicle.has_value()) {
            playerId = e.id;
            break;
        }
    }

    if (playerId == 0) {
        state_ = RaceState::Running;
        logger.Warn("Race", "Play started without a VehicleComponent in scene");
        return true;
    }

    auto placeOnGrid = [&](Entity& carEnt, int slotIdx, RacerState& rs) {
        if (!trackSamples_.empty()) {
            float backOffset = 3.5f + static_cast<float>(slotIdx / 2) * 6.5f;
            float sDist = trackClosedLoop_
                ? std::fmod(trackTotalLength_ - backOffset + trackTotalLength_, trackTotalLength_)
                : std::max(1.5f, static_cast<float>(slotIdx) * 0.1f);
            if (!trackClosedLoop_) {
                sDist = 2.0f + static_cast<float>(slotIdx / 2) * 5.0f;
            }
            TrackSample ts = TrackBuilder::SampleAtDistance(trackSamples_, trackClosedLoop_, sDist);
            float lateral = (slotIdx % 2 == 0 ? -2.2f : 2.2f);
            carEnt.transform.position = ts.position + ts.right * lateral;
            carEnt.transform.position.y = ts.position.y;
            float yaw = std::atan2(ts.tangent.x, ts.tangent.z);
            carEnt.transform.rotationDeg = {0.0f, yaw * kRadToDeg, 0.0f};
            rs.yawRad = yaw;
            rs.trackDistance = sDist;
        } else {
            rs.yawRad = carEnt.transform.rotationDeg.y * kDegToRad;
        }
    };

    if (Entity* playerCar = scene.FindEntity(playerId)) {
        RacerState prs;
        prs.entityId = playerId;
        prs.name = playerCar->name;
        prs.isPlayer = true;
        prs.nextCheckpoint = checkpoints_.size() > 1 ? 1 : 0;
        placeOnGrid(*playerCar, 0, prs);
        racers_.push_back(prs);
        UpdateChaseCamera(*playerCar, racers_.front(), 1.0f);
    }

    // Spawn AI drivers if mode supports opponents
    int aiToSpawn = (config_.mode == "Time Trial") ? 0 : config_.aiCount;
    const Vec4 aiColors[3] = {
        {0.15f, 0.48f, 0.96f, 1.0f},
        {0.95f, 0.72f, 0.12f, 1.0f},
        {0.18f, 0.80f, 0.44f, 1.0f}
    };
    const char* aiNames[3] = {"AI Viper", "AI Apex", "AI Nova"};

    const Entity* playerTemplate = scene.FindEntity(playerId);
    VehicleComponent aiVeh = (playerTemplate && playerTemplate->vehicle) ? *playerTemplate->vehicle : VehicleComponent{};

    for (int i = 0; i < aiToSpawn; ++i) {
        Entity& aiEnt = scene.CreateEntity(aiNames[i % 3]);
        aiEnt.tag = "AI";
        aiEnt.meshRenderer = MeshRendererComponent{"builtin:sample_car", ""};
        aiEnt.material = MaterialComponent{
            {aiColors[i % 3].x, aiColors[i % 3].y, aiColors[i % 3].z, 1.0f},
            0.42f, 0.24f, 0.80f, {0, 0, 0}, false
        };
        aiEnt.vehicle = aiVeh;
        aiEnt.collider = ColliderComponent{ColliderShape::Box, {0.98f, 0.65f, 2.2f}, false};

        RacerState ars;
        ars.entityId = aiEnt.id;
        ars.name = aiEnt.name;
        ars.isPlayer = false;
        ars.nextCheckpoint = checkpoints_.size() > 1 ? 1 : 0;
        placeOnGrid(aiEnt, i + 1, ars);
        racers_.push_back(ars);
    }

    countdownRemaining_ = config_.countdownSec;
    lastCountdownWhole_ = static_cast<int>(std::ceil(countdownRemaining_)) + 1;
    state_ = (countdownRemaining_ > 0.1f) ? RaceState::Countdown : RaceState::Running;
    if (state_ == RaceState::Running) {
        pendingAudioCues_.push_back("go_horn");
        ApplyBlockEffects(blockVM.ExecuteEvent("OnRaceStart", BlockEventContext{}), env);
    }

    (void)terrain;
    UpdateStandings();
    logger.Info("Race", "Started '" + config_.mode + "' with " + std::to_string(racers_.size()) + " cars");
    return true;
}

bool RaceManager::StopSession(Scene& scene, ParticleSystem& particles, Logger& logger) {
    if (!playing_) return false;
    scene.FromJson(editorSnapshot_);
    playing_ = false;
    paused_ = false;
    replaying_ = false;
    state_ = RaceState::Setup;
    racers_.clear();
    replayFrames_.clear();
    particles.Clear();
    pendingAudioCues_.clear();
    pendingToasts_.clear();
    logger.Info("Race", "Stopped play session; editor scene restored");
    return true;
}

void RaceManager::SetPaused(bool paused) {
    if (!playing_) return;
    paused_ = paused;
    if (paused) state_ = RaceState::Paused;
    else if (countdownRemaining_ > 0.0f) state_ = RaceState::Countdown;
    else state_ = RaceState::Running;
}

void RaceManager::ResetPlayerVehicle(Scene& scene) {
    if (!playing_ || racers_.empty()) return;
    RacerState& p = racers_[0];
    Entity* ent = scene.FindEntity(p.entityId);
    if (!ent) return;

    if (!trackSamples_.empty()) {
        TrackSample ts = TrackBuilder::SampleAtDistance(trackSamples_, trackClosedLoop_, p.trackDistance);
        ent->transform.position = ts.position;
        p.yawRad = std::atan2(ts.tangent.x, ts.tangent.z);
        ent->transform.rotationDeg = {0.0f, p.yawRad * kRadToDeg, 0.0f};
    }
    p.velocity = {0, 0, 0};
    p.speedKmh = 0.0f;
    UpdateChaseCamera(*ent, p, 1.0f);
}

void RaceManager::Step(Scene& scene,
                       const TrackDefinition& track,
                       const TerrainConfig& terrain,
                       EnvironmentSettings& env,
                       BlockVM& blockVM,
                       ParticleSystem& particles,
                       float deltaSec) {
    if (!playing_) return;
    if (replaying_) {
        if (!paused_) {
            StepReplay(deltaSec, scene);
        }
        return;
    }
    if (paused_) return;
    float clamped = std::clamp(deltaSec, 0.0f, 0.1f);
    accumulator_ += clamped;
    constexpr float kFixedDt = 1.0f / 60.0f;
    while (accumulator_ >= kFixedDt) {
        FixedTick(scene, track, terrain, env, blockVM, particles, kFixedDt);
        accumulator_ -= kFixedDt;
    }
    particles.Step(clamped);
}

void RaceManager::ApplyBlockEffects(const BlockExecutionEffects& fx, EnvironmentSettings& env) {
    for (const auto& cue : fx.audioCues) pendingAudioCues_.push_back(cue);
    for (const auto& msg : fx.toasts) pendingToasts_.push_back(msg);
    if (fx.speedBoostFactor > 1.01f) {
        boostMultiplier_ = fx.speedBoostFactor;
        boostTimerSec_ = 2.5f;
    }
    if (!fx.newWeather.empty()) {
        env.ApplyWeatherPreset(fx.newWeather);
    }
    if (fx.newTimeOfDay >= 0.0f) {
        env.timeOfDay = fx.newTimeOfDay;
        env.RecomputeLighting();
    }
}

VehicleInput RaceManager::ComputeAIInput(const RacerState& ai, size_t aiIndex) const {
    VehicleInput out;
    if (trackSamples_.empty()) {
        out.throttle = 0.5f;
        return out;
    }

    float lookAhead = 14.0f + ai.speedKmh * 0.10f;
    TrackSample target = TrackBuilder::SampleAtDistance(trackSamples_, trackClosedLoop_, ai.trackDistance + lookAhead);
    TrackSample farAhead = TrackBuilder::SampleAtDistance(trackSamples_, trackClosedLoop_, ai.trackDistance + 30.0f);

    // Slight racing lane offset per AI car
    float laneOffset = (aiIndex % 2 == 0 ? -1.8f : 1.8f);
    Vec3 targetPos = target.position + target.right * laneOffset;

    // Gentle separation from nearby cars
    for (const auto& other : racers_) {
        if (other.entityId == ai.entityId) continue;
        // Avoid using scene lookup here; approximate via trackDistance difference
        float dLong = std::abs(other.trackDistance - ai.trackDistance);
        if (dLong < 5.0f) {
            targetPos += target.right * (aiIndex % 2 == 0 ? -1.5f : 1.5f);
            break;
        }
    }

    Vec3 fwd{std::sin(ai.yawRad), 0.0f, std::cos(ai.yawRad)};
    Vec3 toTarget = targetPos - TrackBuilder::SampleAtDistance(trackSamples_, trackClosedLoop_, ai.trackDistance).position;
    toTarget.y = 0.0f;
    // Actually steer relative to car's actual current yaw toward targetPos:
    (void)toTarget;
    // Note: AI actual position is passed from SimulateVehicle? Let's use nearest sample + car position in FixedTick if needed,
    // or pass car pos. Even simpler: store lastPos or keep ComputeAIInput taking Entity pos! Let's fix that cleanly below.
    float curvature = 1.0f - std::clamp(Dot(target.tangent, farAhead.tangent), 0.0f, 1.0f);
    float targetSpeedKmh = (175.0f - curvature * 220.0f) * config_.aiDifficulty;
    targetSpeedKmh = std::clamp(targetSpeedKmh, 48.0f, 210.0f);

    out.throttle = (ai.speedKmh < targetSpeedKmh) ? config_.aiDifficulty : 0.0f;
    out.brake = (ai.speedKmh > targetSpeedKmh + 14.0f) ? 0.65f : 0.0f;
    (void)fwd;
    return out;
}

void RaceManager::SimulateVehicle(RacerState& r,
                                  Entity& ent,
                                  const VehicleInput& inp,
                                  const TerrainConfig& terrain,
                                  const EnvironmentSettings& env,
                                  ParticleSystem& particles,
                                  float dt) {
    VehicleComponent vc = ent.vehicle.value_or(VehicleComponent{});
    float mass = std::max(vc.massKg, 200.0f);

    Vec3 forward{std::sin(r.yawRad), 0.0f, std::cos(r.yawRad)};
    Vec3 right{std::cos(r.yawRad), 0.0f, -std::sin(r.yawRad)};

    float forwardSpeed = Dot(r.velocity, forward);
    float lateralSpeed = Dot(r.velocity, right);

    float throttle = std::clamp(inp.throttle, 0.0f, 1.0f);
    float brake = std::clamp(inp.brake, 0.0f, 1.0f);
    float steer = std::clamp(inp.steer, -1.0f, 1.0f);

    float engineBoost = r.isPlayer ? boostMultiplier_ : 1.0f;
    float driveForce = throttle * vc.maxEngineForce * engineBoost;
    float brakeForce = 0.0f;
    if (brake > 0.01f) {
        if (forwardSpeed > 0.6f) brakeForce = -brake * vc.maxBrakeForce;
        else driveForce -= brake * vc.maxEngineForce * 0.45f;
    }
    if (inp.handbrake) {
        brakeForce -= std::copysign(1.0f, forwardSpeed) * vc.maxBrakeForce * 0.65f;
    }

    float speed = Length(r.velocity);
    float aeroDrag = 0.5f * 1.225f * vc.dragCoeff * 2.2f * speed * speed;
    float rolling = 160.0f * (speed > 0.05f ? 1.0f : 0.0f);
    float dragAlongFwd = (forwardSpeed >= 0.0f ? -1.0f : 1.0f) * (aeroDrag + rolling);

    float netFwdAccel = (driveForce + brakeForce + dragAlongFwd) / mass;
    forwardSpeed += netFwdAccel * dt;
    if (std::abs(forwardSpeed) < 0.03f && throttle < 0.01f && brake < 0.01f) {
        forwardSpeed = 0.0f;
    }

    // Wetness reduces lateral tire grip cleanly
    float wetPenalty = 1.0f - env.wetness * 0.34f;
    float gripFactor = vc.tireGrip * wetPenalty * (inp.handbrake ? 0.35f : 1.0f);
    lateralSpeed *= std::exp(-gripFactor * 8.5f * dt);

    float maxSteerRad = vc.maxSteerDeg * kDegToRad;
    float speedFactor = 1.0f / (1.0f + std::abs(forwardSpeed) * 0.024f);
    float steerAngle = -steer * maxSteerRad * speedFactor;
    if (std::abs(forwardSpeed) > 0.25f) {
        float turnRate = (forwardSpeed / std::max(vc.wheelbase, 1.0f)) * std::tan(steerAngle);
        r.yawRad += turnRate * dt;
    }

    Vec3 newFwd{std::sin(r.yawRad), 0.0f, std::cos(r.yawRad)};
    Vec3 newRight{std::cos(r.yawRad), 0.0f, -std::sin(r.yawRad)};
    r.velocity = newFwd * forwardSpeed + newRight * lateralSpeed;
    ent.transform.position += r.velocity * dt;

    // Track barrier containment & ground height conformance
    if (!trackSamples_.empty()) {
        TrackSample nearest;
        float distFromCenter = TrackBuilder::DistanceToTrackXZ(trackSamples_, ent.transform.position, &nearest);
        float maxLat = nearest.width * 0.5f + 0.35f;
        Vec3 offset = ent.transform.position - nearest.position;
        offset.y = 0.0f;
        float latSigned = Dot(offset, nearest.right);
        if (std::abs(latSigned) > maxLat && distFromCenter < nearest.width * 1.4f) {
            float clampedLat = std::copysign(maxLat, latSigned);
            ent.transform.position.x = nearest.position.x + nearest.right.x * clampedLat;
            ent.transform.position.z = nearest.position.z + nearest.right.z * clampedLat;
            if (speed > 8.0f) {
                particles.EmitBurst(ent.transform.position + Vec3{0, 0.45f, 0}, -r.velocity * 0.25f, 4,
                                    ParticleEmitterConfig::FromPreset("Sparks"));
            }
            // Dampen outward velocity on barrier scrape
            r.velocity *= 0.82f;
        }
        if (distFromCenter <= nearest.width * 0.85f) {
            ent.transform.position.y = nearest.position.y;
        } else {
            ent.transform.position.y = WorldBuilder::SampleTerrainHeight(terrain, ent.transform.position.x, ent.transform.position.z, trackSamples_);
        }
        r.trackDistance = nearest.distanceAlongTrack;
    } else {
        ent.transform.position.y = 0.0f;
    }

    ent.transform.rotationDeg.y = r.yawRad * kRadToDeg;

    // Telemetry
    r.speedKmh = std::abs(forwardSpeed) * 3.6f;
    int gear = 1;
    if (r.speedKmh > 195.0f) gear = 6;
    else if (r.speedKmh > 145.0f) gear = 5;
    else if (r.speedKmh > 105.0f) gear = 4;
    else if (r.speedKmh > 68.0f) gear = 3;
    else if (r.speedKmh > 34.0f) gear = 2;
    r.gear = (forwardSpeed < -0.5f) ? 0 : gear;

    float gearTop = 42.0f * static_cast<float>(std::max(gear, 1));
    float rpmNorm = std::clamp(std::fmod(r.speedKmh, gearTop) / gearTop + throttle * 0.25f, 0.0f, 1.0f);
    r.rpm = 950.0f + rpmNorm * 6850.0f;
    r.slipRatio = std::clamp(std::abs(lateralSpeed) / std::max(speed, 1.0f), 0.0f, 1.0f);

    if (r.slipRatio > 0.22f && r.speedKmh > 25.0f) {
        r.driftScore += r.slipRatio * r.speedKmh * dt * 1.5f;
        particles.EmitBurst(ent.transform.position - newFwd * 1.3f + Vec3{0, 0.18f, 0}, {0, 0.8f, 0}, 1,
                            ParticleEmitterConfig::FromPreset("Tire Smoke"));
    }
    if (r.isPlayer && boostTimerSec_ > 0.0f) {
        particles.EmitBurst(ent.transform.position - newFwd * 2.15f + Vec3{0, 0.35f, 0}, -newFwd * 4.0f, 2,
                            ParticleEmitterConfig::FromPreset("Exhaust Flame"));
    }
    if (r.isPlayer && env.weather == "Rain") {
        particles.EmitBurst(ent.transform.position + newFwd * 8.0f + Vec3{0, 8.5f, 0}, {0, -14.0f, 0}, 3,
                            ParticleEmitterConfig::FromPreset("Rain"));
    }
}

void RaceManager::FixedTick(Scene& scene,
                            const TrackDefinition& track,
                            const TerrainConfig& terrain,
                            EnvironmentSettings& env,
                            BlockVM& blockVM,
                            ParticleSystem& particles,
                            float dt) {
    (void)track;
    if (state_ == RaceState::Countdown) {
        countdownRemaining_ -= dt;
        int whole = static_cast<int>(std::ceil(std::max(countdownRemaining_, 0.0f)));
        if (whole < lastCountdownWhole_ && whole > 0) {
            lastCountdownWhole_ = whole;
            pendingAudioCues_.push_back("countdown_beep");
        }
        if (countdownRemaining_ <= 0.0f) {
            countdownRemaining_ = 0.0f;
            state_ = RaceState::Running;
            pendingAudioCues_.push_back("go_horn");
            ApplyBlockEffects(blockVM.ExecuteEvent("OnRaceStart", BlockEventContext{}), env);
        }
        if (!racers_.empty()) {
            if (Entity* pe = scene.FindEntity(racers_[0].entityId)) {
                UpdateChaseCamera(*pe, racers_[0], dt);
            }
        }
        return;
    }

    if (state_ != RaceState::Running) return;

    raceClockSec_ += dt;
    if (boostTimerSec_ > 0.0f) {
        boostTimerSec_ -= dt;
        if (boostTimerSec_ <= 0.0f) boostMultiplier_ = 1.0f;
    }

    for (size_t i = 0; i < racers_.size(); ++i) {
        RacerState& r = racers_[i];
        Entity* ent = scene.FindEntity(r.entityId);
        if (!ent) continue;

        VehicleInput inp;
        if (r.isPlayer) {
            inp = playerInput_;
        } else if (r.finished) {
            inp.brake = 0.5f;
        } else {
            inp = ComputeAIInput(r, i);
            // Compute actual world-space steering toward lookahead point
            if (!trackSamples_.empty()) {
                float lookAhead = 13.0f + r.speedKmh * 0.08f;
                TrackSample target = TrackBuilder::SampleAtDistance(trackSamples_, trackClosedLoop_, r.trackDistance + lookAhead);
                float laneOffset = (i % 2 == 0 ? -1.8f : 1.8f);
                Vec3 tgt = target.position + target.right * laneOffset;
                Vec3 toTgt = Normalize({tgt.x - ent->transform.position.x, 0.0f, tgt.z - ent->transform.position.z});
                Vec3 right{std::cos(r.yawRad), 0.0f, -std::sin(r.yawRad)};
                Vec3 fwd{std::sin(r.yawRad), 0.0f, std::cos(r.yawRad)};
                float crossY = Dot(toTgt, right);
                float dotFwd = Dot(toTgt, fwd);
                if (dotFwd < 0.0f) {
                    inp.steer = (crossY >= 0.0f) ? 1.0f : -1.0f;
                } else {
                    inp.steer = std::clamp(crossY * 1.85f, -1.0f, 1.0f);
                }
            }
        }

        SimulateVehicle(r, *ent, inp, terrain, env, particles, dt);

        // Player speed threshold block trigger
        if (r.isPlayer && !highSpeedTriggered_ && r.speedKmh > 130.0f) {
            highSpeedTriggered_ = true;
            BlockEventContext bctx{r.speedKmh, r.currentLap, r.nextCheckpoint, r.rank};
            ApplyBlockEffects(blockVM.ExecuteEvent("OnSpeedAbove", bctx), env);
        } else if (r.isPlayer && r.speedKmh < 100.0f) {
            highSpeedTriggered_ = false;
        }

        // Checkpoint & lap progression
        if (!r.finished && !checkpoints_.empty()) {
            const auto& gate = checkpoints_[r.nextCheckpoint];
            float distToGate = std::hypot(ent->transform.position.x - gate.center.x,
                                          ent->transform.position.z - gate.center.z);
            if (distToGate <= gate.width * 0.78f) {
                r.checkpointsPassed++;
                if (r.isPlayer) {
                    BlockEventContext bctx{r.speedKmh, r.currentLap, r.nextCheckpoint, r.rank};
                    ApplyBlockEffects(blockVM.ExecuteEvent("OnCheckpoint", bctx), env);
                }

                if (trackClosedLoop_) {
                    int prevCp = r.nextCheckpoint;
                    r.nextCheckpoint = (r.nextCheckpoint + 1) % static_cast<int>(checkpoints_.size());
                    if (prevCp != 0 && r.nextCheckpoint == 0) {
                        // Approaching start/finish line next
                    } else if (prevCp == 0 && r.checkpointsPassed >= static_cast<int>(checkpoints_.size())) {
                        r.lastLapSec = raceClockSec_ - r.currentLapStartSec;
                        if (r.bestLapSec <= 0.0f || r.lastLapSec < r.bestLapSec) {
                            r.bestLapSec = r.lastLapSec;
                        }
                        r.currentLapStartSec = raceClockSec_;
                        if (r.currentLap >= config_.totalLaps && config_.mode != "Time Trial") {
                            r.finished = true;
                            r.finishTimeSec = raceClockSec_;
                            if (r.isPlayer) {
                                state_ = RaceState::Finished;
                                BlockEventContext bctx{r.speedKmh, r.currentLap, 0, r.rank};
                                ApplyBlockEffects(blockVM.ExecuteEvent("OnRaceFinish", bctx), env);
                            }
                        } else {
                            r.currentLap++;
                            if (r.isPlayer) {
                                BlockEventContext bctx{r.speedKmh, r.currentLap, 0, r.rank};
                                ApplyBlockEffects(blockVM.ExecuteEvent("OnLapComplete", bctx), env);
                            }
                        }
                    }
                } else {
                    if (r.nextCheckpoint + 1 >= static_cast<int>(checkpoints_.size())) {
                        r.finished = true;
                        r.finishTimeSec = raceClockSec_;
                        r.lastLapSec = raceClockSec_;
                        r.bestLapSec = raceClockSec_;
                        if (r.isPlayer) {
                            state_ = RaceState::Finished;
                            BlockEventContext bctx{r.speedKmh, 1, r.nextCheckpoint, r.rank};
                            ApplyBlockEffects(blockVM.ExecuteEvent("OnRaceFinish", bctx), env);
                        }
                    } else {
                        r.nextCheckpoint++;
                    }
                }
            }
        }

        float cpFrac = checkpoints_.empty() ? 0.0f : static_cast<float>(r.checkpointsPassed);
        r.totalProgressMeters = (r.finished ? 1e6f : 0.0f) + cpFrac * 100.0f + r.trackDistance;

        if (r.isPlayer) {
            UpdateChaseCamera(*ent, r, dt);
        }
    }

    UpdateStandings();

    replayRecordAccum_ += dt;
    if (replayRecordAccum_ >= 0.05f) {
        replayRecordAccum_ = 0.0f;
        RecordReplayFrame(scene);
    }
}

void RaceManager::RecordReplayFrame(const Scene& scene) {
    if (replayFrames_.size() >= 1200) {
        replayFrames_.erase(replayFrames_.begin());
    }
    ReplayFrame rf;
    rf.timeSec = raceClockSec_;
    for (const auto& r : racers_) {
        if (const Entity* e = scene.FindEntity(r.entityId)) {
            rf.racers.push_back({r.entityId, e->transform.position, r.yawRad, r.speedKmh});
        }
    }
    replayFrames_.push_back(std::move(rf));
}

bool RaceManager::StartReplay() {
    if (!playing_ || replayFrames_.size() < 2) return false;
    replaying_ = true;
    paused_ = false;
    replayTimeSec_ = replayFrames_.front().timeSec;
    return true;
}

void RaceManager::StopReplay() {
    replaying_ = false;
}

void RaceManager::ScrubReplay(float timeSec, Scene& scene) {
    if (replayFrames_.empty()) return;
    float minT = replayFrames_.front().timeSec;
    float maxT = replayFrames_.back().timeSec;
    replayTimeSec_ = std::clamp(timeSec, minT, maxT);

    size_t idx0 = 0;
    for (size_t i = 0; i + 1 < replayFrames_.size(); ++i) {
        if (replayTimeSec_ >= replayFrames_[i].timeSec && replayTimeSec_ <= replayFrames_[i + 1].timeSec) {
            idx0 = i;
            break;
        }
    }
    size_t idx1 = std::min(idx0 + 1, replayFrames_.size() - 1);
    const auto& f0 = replayFrames_[idx0];
    const auto& f1 = replayFrames_[idx1];
    float span = std::max(f1.timeSec - f0.timeSec, 1e-4f);
    float u = std::clamp((replayTimeSec_ - f0.timeSec) / span, 0.0f, 1.0f);

    for (size_t rIdx = 0; rIdx < f0.racers.size(); ++rIdx) {
        const auto& s0 = f0.racers[rIdx];
        ReplayRacerSample s1 = (rIdx < f1.racers.size() && f1.racers[rIdx].entityId == s0.entityId) ? f1.racers[rIdx] : s0;
        if (Entity* ent = scene.FindEntity(s0.entityId)) {
            ent->transform.position = Lerp(s0.position, s1.position, u);
            float yaw = s0.yawRad + (s1.yawRad - s0.yawRad) * u;
            ent->transform.rotationDeg.y = yaw * kRadToDeg;
        }
    }
}

void RaceManager::StepReplay(float deltaSec, Scene& scene) {
    if (!replaying_ || replayFrames_.empty()) return;
    replayTimeSec_ += deltaSec * replaySpeed_;
    if (replayTimeSec_ > replayFrames_.back().timeSec) {
        replayTimeSec_ = replayFrames_.front().timeSec;
    }
    ScrubReplay(replayTimeSec_, scene);
}

std::string RaceManager::GetReplayInfoJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["available"] = replayFrames_.size() >= 2;
    j["replaying"] = replaying_;
    j["frameCount"] = static_cast<int>(replayFrames_.size());
    j["minTimeSec"] = replayFrames_.empty() ? 0.0f : replayFrames_.front().timeSec;
    j["maxTimeSec"] = replayFrames_.empty() ? 0.0f : replayFrames_.back().timeSec;
    j["currentTimeSec"] = replayTimeSec_;
    j["speed"] = replaySpeed_;
    return j.Dump(0);
}

void RaceManager::UpdateStandings() {
    std::vector<size_t> order(racers_.size());
    std::iota(order.begin(), order.end(), 0);
    std::sort(order.begin(), order.end(), [&](size_t a, size_t b) {
        const auto& ra = racers_[a];
        const auto& rb = racers_[b];
        if (ra.finished != rb.finished) return ra.finished > rb.finished;
        if (ra.finished && rb.finished) return ra.finishTimeSec < rb.finishTimeSec;
        return ra.totalProgressMeters > rb.totalProgressMeters;
    });
    for (size_t rankIdx = 0; rankIdx < order.size(); ++rankIdx) {
        racers_[order[rankIdx]].rank = static_cast<int>(rankIdx + 1);
    }
}

void RaceManager::UpdateChaseCamera(const Entity& playerEnt, const RacerState& playerState, float dt) {
    Vec3 fwd{std::sin(playerState.yawRad), 0.0f, std::cos(playerState.yawRad)};
    Vec3 desiredPos = playerEnt.transform.position - fwd * 6.8f + Vec3{0.0f, 2.55f, 0.0f};
    Vec3 desiredTarget = playerEnt.transform.position + fwd * 3.0f + Vec3{0.0f, 0.9f, 0.0f};
    float alpha = std::clamp(dt * 8.0f, 0.0f, 1.0f);
    chaseCamPos_ = Lerp(chaseCamPos_, desiredPos, alpha);
    chaseCamTarget_ = Lerp(chaseCamTarget_, desiredTarget, alpha);
}

std::string RaceManager::GetTelemetryAndStandingsJson(bool drainCues) {
    JsonValue j = JsonValue::MakeObject();
    bool hasPlayer = !racers_.empty();
    RacerState p = hasPlayer ? racers_[0] : RacerState{};

    j["active"] = playing_ && hasPlayer;
    j["vehicleEntityId"] = p.entityId;
    j["raceState"] = RaceStateToStr(state_);
    j["mode"] = config_.mode;
    j["countdownSec"] = countdownRemaining_;
    j["raceClockSec"] = raceClockSec_;
    j["speedKmh"] = p.speedKmh;
    j["rpm"] = p.rpm;
    j["gear"] = p.gear;
    j["slipRatio"] = p.slipRatio;
    j["currentLap"] = p.currentLap;
    j["totalLaps"] = config_.totalLaps;
    j["lastLapSec"] = p.lastLapSec;
    j["bestLapSec"] = p.bestLapSec;
    j["position"] = p.rank;
    j["totalRacers"] = static_cast<int>(racers_.size());
    j["driftScore"] = p.driftScore;
    j["finished"] = p.finished;

    JsonValue cp = JsonValue::MakeArray();
    cp.PushBack(chaseCamPos_.x); cp.PushBack(chaseCamPos_.y); cp.PushBack(chaseCamPos_.z);
    j["chaseCamPos"] = std::move(cp);

    JsonValue ct = JsonValue::MakeArray();
    ct.PushBack(chaseCamTarget_.x); ct.PushBack(chaseCamTarget_.y); ct.PushBack(chaseCamTarget_.z);
    j["chaseCamTarget"] = std::move(ct);

    JsonValue st = JsonValue::MakeArray();
    for (const auto& r : racers_) {
        JsonValue rj = JsonValue::MakeObject();
        rj["name"] = r.name;
        rj["isPlayer"] = r.isPlayer;
        rj["rank"] = r.rank;
        rj["lap"] = r.currentLap;
        rj["speedKmh"] = r.speedKmh;
        rj["finished"] = r.finished;
        rj["finishTimeSec"] = r.finishTimeSec;
        st.PushBack(std::move(rj));
    }
    j["standings"] = std::move(st);

    JsonValue cues = JsonValue::MakeArray();
    for (const auto& c : pendingAudioCues_) cues.PushBack(c);
    j["audioCues"] = std::move(cues);

    JsonValue toasts = JsonValue::MakeArray();
    for (const auto& t : pendingToasts_) toasts.PushBack(t);
    j["toasts"] = std::move(toasts);

    if (drainCues) {
        pendingAudioCues_.clear();
        pendingToasts_.clear();
    }

    return j.Dump(0);
}

} // namespace zre
