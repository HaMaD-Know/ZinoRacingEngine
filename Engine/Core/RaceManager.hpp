#pragma once

#include "Core/BlockVM.hpp"
#include "Core/Logger.hpp"
#include "Core/Scene.hpp"
#include "Core/Track.hpp"
#include "Core/VehicleRuntime.hpp"
#include "Core/World.hpp"

#include <cstdint>
#include <string>
#include <vector>

namespace zre {

enum class RaceState {
    Setup = 0,
    Grid = 1,
    Countdown = 2,
    Running = 3,
    Paused = 4,
    Finished = 5,
    Results = 6
};

struct RaceConfig {
    std::string mode = "Circuit Race"; // Circuit Race, Time Trial, Drift Challenge, Drag Race
    int totalLaps = 3;
    int aiCount = 2;
    float aiDifficulty = 0.80f;
    float countdownSec = 3.0f;

    JsonValue ToJson() const;
    bool FromJson(const JsonValue& j);
};

struct RacerState {
    uint64_t entityId = 0;
    std::string name;
    bool isPlayer = false;
    Vec3 velocity{0, 0, 0};
    float yawRad = 0.0f;
    float speedKmh = 0.0f;
    float rpm = 950.0f;
    int gear = 1;
    float slipRatio = 0.0f;
    int currentLap = 1;
    int nextCheckpoint = 1;
    int checkpointsPassed = 0;
    float trackDistance = 0.0f;
    float totalProgressMeters = 0.0f;
    float currentLapStartSec = 0.0f;
    float lastLapSec = 0.0f;
    float bestLapSec = 0.0f;
    float driftScore = 0.0f;
    bool finished = false;
    float finishTimeSec = 0.0f;
    int rank = 1;
};

class RaceManager {
public:
    void SetConfig(const RaceConfig& cfg) { config_ = cfg; }
    const RaceConfig& GetConfig() const { return config_; }

    bool StartSession(Scene& scene,
                      const TrackDefinition& track,
                      const TerrainConfig& terrain,
                      EnvironmentSettings& env,
                      BlockVM& blockVM,
                      Logger& logger);

    bool StopSession(Scene& scene, Logger& logger);
    void SetPaused(bool paused);
    bool IsPlaying() const { return playing_; }
    bool IsPaused() const { return paused_; }
    RaceState GetState() const { return state_; }

    void SetPlayerInput(const VehicleInput& input) { playerInput_ = input; }
    void ResetPlayerVehicle(Scene& scene);

    void Step(Scene& scene,
              const TrackDefinition& track,
              const TerrainConfig& terrain,
              EnvironmentSettings& env,
              BlockVM& blockVM,
              float deltaSec);

    std::string GetTelemetryAndStandingsJson(bool drainCues = true);

private:
    RaceConfig config_;
    bool playing_ = false;
    bool paused_ = false;
    RaceState state_ = RaceState::Setup;
    JsonValue editorSnapshot_;

    std::vector<TrackSample> trackSamples_;
    std::vector<CheckpointGate> checkpoints_;
    float trackTotalLength_ = 0.0f;
    bool trackClosedLoop_ = true;

    std::vector<RacerState> racers_;
    VehicleInput playerInput_;
    float accumulator_ = 0.0f;
    float countdownRemaining_ = 0.0f;
    int lastCountdownWhole_ = 4;
    float raceClockSec_ = 0.0f;
    float boostTimerSec_ = 0.0f;
    float boostMultiplier_ = 1.0f;
    bool highSpeedTriggered_ = false;

    Vec3 chaseCamPos_{0, 3, -8};
    Vec3 chaseCamTarget_{0, 1, 0};

    std::vector<std::string> pendingAudioCues_;
    std::vector<std::string> pendingToasts_;

    void FixedTick(Scene& scene,
                   const TrackDefinition& track,
                   const TerrainConfig& terrain,
                   EnvironmentSettings& env,
                   BlockVM& blockVM,
                   float dt);

    VehicleInput ComputeAIInput(const RacerState& ai, size_t aiIndex) const;
    void SimulateVehicle(RacerState& r,
                         Entity& ent,
                         const VehicleInput& inp,
                         const TerrainConfig& terrain,
                         const EnvironmentSettings& env,
                         float dt);
    void ApplyBlockEffects(const BlockExecutionEffects& fx, EnvironmentSettings& env);
    void UpdateStandings();
    void UpdateChaseCamera(const Entity& playerEnt, const RacerState& playerState, float dt);
};

} // namespace zre
