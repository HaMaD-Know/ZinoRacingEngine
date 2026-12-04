#include "Core/VehicleRuntime.hpp"
#include "Core/Json.hpp"

#include <algorithm>
#include <cmath>

namespace zre {

bool VehicleRuntime::StartPlay(Scene& scene, Logger& logger) {
    if (playing_) return true;
    editorSnapshot_ = scene.ToJson();
    playing_ = true;
    paused_ = false;
    accumulator_ = 0.0f;
    velocity_ = {0, 0, 0};
    input_ = VehicleInput{};
    activeVehicleId_ = 0;

    for (const auto& e : scene.GetEntities()) {
        if (e.vehicle.has_value()) {
            activeVehicleId_ = e.id;
            initialPos_ = e.transform.position;
            initialRotDeg_ = e.transform.rotationDeg;
            yawRad_ = initialRotDeg_.y * kDegToRad;
            break;
        }
    }

    telemetry_ = VehicleTelemetry{};
    telemetry_.active = (activeVehicleId_ != 0);
    telemetry_.vehicleEntityId = activeVehicleId_;
    if (Entity* car = scene.FindEntity(activeVehicleId_)) {
        UpdateChaseCamera(*car, 1.0f);
        logger.Info("Play", "Play mode started with vehicle '" + car->name + "'");
    } else {
        logger.Info("Play", "Play mode started (no VehicleComponent in scene)");
    }
    return true;
}

bool VehicleRuntime::StopPlay(Scene& scene, Logger& logger) {
    if (!playing_) return false;
    scene.FromJson(editorSnapshot_);
    playing_ = false;
    paused_ = false;
    telemetry_ = VehicleTelemetry{};
    velocity_ = {0, 0, 0};
    activeVehicleId_ = 0;
    logger.Info("Play", "Play mode stopped; editor scene restored");
    return true;
}

void VehicleRuntime::ResetVehicle(Scene& scene) {
    if (!playing_ || activeVehicleId_ == 0) return;
    if (Entity* car = scene.FindEntity(activeVehicleId_)) {
        car->transform.position = initialPos_;
        car->transform.rotationDeg = initialRotDeg_;
        velocity_ = {0, 0, 0};
        yawRad_ = initialRotDeg_.y * kDegToRad;
        UpdateChaseCamera(*car, 1.0f);
    }
}

void VehicleRuntime::Step(Scene& scene, float deltaSec) {
    if (!playing_ || paused_) return;
    float clamped = std::clamp(deltaSec, 0.0f, 0.1f);
    accumulator_ += clamped;
    constexpr float kFixedDt = 1.0f / 60.0f;
    while (accumulator_ >= kFixedDt) {
        FixedTick(scene, kFixedDt);
        accumulator_ -= kFixedDt;
    }
}

void VehicleRuntime::FixedTick(Scene& scene, float dt) {
    if (activeVehicleId_ == 0) return;
    Entity* car = scene.FindEntity(activeVehicleId_);
    if (!car || !car->vehicle.has_value()) return;

    const VehicleComponent& vc = *car->vehicle;
    float mass = std::max(vc.massKg, 200.0f);

    Vec3 forward{std::sin(yawRad_), 0.0f, std::cos(yawRad_)};
    Vec3 right{std::cos(yawRad_), 0.0f, -std::sin(yawRad_)};

    float forwardSpeed = Dot(velocity_, forward);
    float lateralSpeed = Dot(velocity_, right);

    float throttle = std::clamp(input_.throttle, 0.0f, 1.0f);
    float brake = std::clamp(input_.brake, 0.0f, 1.0f);
    float steer = std::clamp(input_.steer, -1.0f, 1.0f);

    // Engine & braking forces
    float driveForce = throttle * vc.maxEngineForce;
    float brakeForce = 0.0f;
    if (brake > 0.01f) {
        if (forwardSpeed > 0.6f) {
            brakeForce = -brake * vc.maxBrakeForce;
        } else {
            // Reverse gear when stopped/moving backward
            driveForce -= brake * vc.maxEngineForce * 0.45f;
        }
    }
    if (input_.handbrake) {
        brakeForce -= std::copysign(1.0f, forwardSpeed) * vc.maxBrakeForce * 0.65f;
    }

    // Aerodynamic drag + rolling resistance
    float speed = Length(velocity_);
    float aeroDrag = 0.5f * 1.225f * vc.dragCoeff * 2.2f * speed * speed;
    float rolling = 160.0f * (speed > 0.05f ? 1.0f : 0.0f);
    float dragAlongFwd = (forwardSpeed >= 0.0f ? -1.0f : 1.0f) * (aeroDrag + rolling);

    float netFwdAccel = (driveForce + brakeForce + dragAlongFwd) / mass;
    forwardSpeed += netFwdAccel * dt;
    if (std::abs(forwardSpeed) < 0.03f && throttle < 0.01f && brake < 0.01f) {
        forwardSpeed = 0.0f;
    }

    // Lateral tire friction (reduced when handbrake is held for drifting)
    float gripFactor = vc.tireGrip * (input_.handbrake ? 0.35f : 1.0f);
    float lateralDamping = std::exp(-gripFactor * 8.5f * dt);
    lateralSpeed *= lateralDamping;

    // Bicycle steering model with speed sensitivity
    float maxSteerRad = vc.maxSteerDeg * kDegToRad;
    float speedFactor = 1.0f / (1.0f + std::abs(forwardSpeed) * 0.025f);
    float steerAngle = -steer * maxSteerRad * speedFactor;
    if (std::abs(forwardSpeed) > 0.25f) {
        float turnRate = (forwardSpeed / std::max(vc.wheelbase, 1.0f)) * std::tan(steerAngle);
        yawRad_ += turnRate * dt;
    }

    Vec3 newForward{std::sin(yawRad_), 0.0f, std::cos(yawRad_)};
    Vec3 newRight{std::cos(yawRad_), 0.0f, -std::sin(yawRad_)};
    velocity_ = newForward * forwardSpeed + newRight * lateralSpeed;

    car->transform.position += velocity_ * dt;
    car->transform.position.y = initialPos_.y;
    car->transform.rotationDeg.y = yawRad_ * kRadToDeg;

    // Telemetry
    float kmh = std::abs(forwardSpeed) * 3.6f;
    telemetry_.active = true;
    telemetry_.vehicleEntityId = car->id;
    telemetry_.speedKmh = kmh;
    int gear = 1;
    if (kmh > 195.0f) gear = 6;
    else if (kmh > 145.0f) gear = 5;
    else if (kmh > 105.0f) gear = 4;
    else if (kmh > 68.0f) gear = 3;
    else if (kmh > 34.0f) gear = 2;
    telemetry_.gear = (forwardSpeed < -0.5f) ? 0 : gear; // 0 = Reverse

    float gearTop = 42.0f * static_cast<float>(std::max(gear, 1));
    float rpmNorm = std::clamp(std::fmod(kmh, gearTop) / gearTop + throttle * 0.25f, 0.0f, 1.0f);
    telemetry_.rpm = 950.0f + rpmNorm * 6850.0f;
    telemetry_.slipRatio = std::clamp(std::abs(lateralSpeed) / std::max(speed, 1.0f), 0.0f, 1.0f);

    UpdateChaseCamera(*car, dt);
}

void VehicleRuntime::UpdateChaseCamera(const Entity& car, float dt) {
    Vec3 fwd{std::sin(yawRad_), 0.0f, std::cos(yawRad_)};
    Vec3 desiredPos = car.transform.position - fwd * 6.8f + Vec3{0.0f, 2.55f, 0.0f};
    Vec3 desiredTarget = car.transform.position + fwd * 3.0f + Vec3{0.0f, 0.9f, 0.0f};
    float alpha = std::clamp(dt * 8.0f, 0.0f, 1.0f);
    telemetry_.chaseCamPos = Lerp(telemetry_.chaseCamPos, desiredPos, alpha);
    telemetry_.chaseCamTarget = Lerp(telemetry_.chaseCamTarget, desiredTarget, alpha);
}

std::string VehicleRuntime::GetTelemetryJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["active"] = telemetry_.active;
    j["vehicleEntityId"] = telemetry_.vehicleEntityId;
    j["speedKmh"] = telemetry_.speedKmh;
    j["rpm"] = telemetry_.rpm;
    j["gear"] = telemetry_.gear;
    j["slipRatio"] = telemetry_.slipRatio;
    JsonValue cp = JsonValue::MakeArray();
    cp.PushBack(telemetry_.chaseCamPos.x);
    cp.PushBack(telemetry_.chaseCamPos.y);
    cp.PushBack(telemetry_.chaseCamPos.z);
    j["chaseCamPos"] = std::move(cp);
    JsonValue ct = JsonValue::MakeArray();
    ct.PushBack(telemetry_.chaseCamTarget.x);
    ct.PushBack(telemetry_.chaseCamTarget.y);
    ct.PushBack(telemetry_.chaseCamTarget.z);
    j["chaseCamTarget"] = std::move(ct);
    return j.Dump(0);
}

} // namespace zre
