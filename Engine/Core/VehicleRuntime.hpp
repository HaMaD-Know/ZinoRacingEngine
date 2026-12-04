#pragma once

#include "Core/Logger.hpp"
#include "Core/Scene.hpp"

#include <cstdint>
#include <string>

namespace zre {

struct VehicleInput {
    float throttle = 0.0f;  // 0..1
    float brake = 0.0f;     // 0..1
    float steer = 0.0f;     // -1 (left) .. +1 (right)
    bool handbrake = false;
};

struct VehicleTelemetry {
    bool active = false;
    uint64_t vehicleEntityId = 0;
    float speedKmh = 0.0f;
    float rpm = 900.0f;
    int gear = 1;
    float slipRatio = 0.0f;
    Vec3 chaseCamPos{0.0f, 3.0f, -8.0f};
    Vec3 chaseCamTarget{0.0f, 1.0f, 0.0f};
};

class VehicleRuntime {
public:
    bool StartPlay(Scene& scene, Logger& logger);
    bool StopPlay(Scene& scene, Logger& logger);
    void SetPaused(bool paused) { paused_ = paused; }
    bool IsPlaying() const { return playing_; }
    bool IsPaused() const { return paused_; }

    void SetInput(const VehicleInput& input) { input_ = input; }
    void Step(Scene& scene, float deltaSec);
    void ResetVehicle(Scene& scene);

    const VehicleTelemetry& GetTelemetry() const { return telemetry_; }
    std::string GetTelemetryJson() const;

private:
    bool playing_ = false;
    bool paused_ = false;
    JsonValue editorSnapshot_;
    VehicleInput input_;
    VehicleTelemetry telemetry_;

    uint64_t activeVehicleId_ = 0;
    Vec3 initialPos_{0, 0, 0};
    Vec3 initialRotDeg_{0, 0, 0};
    Vec3 velocity_{0, 0, 0};
    float yawRad_ = 0.0f;
    float accumulator_ = 0.0f;

    void FixedTick(Scene& scene, float dt);
    void UpdateChaseCamera(const Entity& car, float dt);
};

} // namespace zre
