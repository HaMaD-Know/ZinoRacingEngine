#include "Core/Validator.hpp"
#include "Core/Json.hpp"
#include "Core/PathUtil.hpp"

#include <filesystem>
#include <unordered_set>

namespace zre {

namespace fs = std::filesystem;

std::string ProjectValidationReport::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["passed"] = passed;
    j["entityCount"] = entityCount;
    j["assetCount"] = assetCount;
    j["brokenParentCount"] = brokenParentCount;
    j["missingAssetFileCount"] = missingAssetFileCount;

    JsonValue ea = JsonValue::MakeArray();
    for (const auto& e : errors) ea.PushBack(e);
    j["errors"] = std::move(ea);

    JsonValue wa = JsonValue::MakeArray();
    for (const auto& w : warnings) wa.PushBack(w);
    j["warnings"] = std::move(wa);
    return j.Dump(0);
}

ProjectValidationReport ProjectValidator::Validate(const ProjectInfo& info,
                                                   const std::vector<AssetRecord>& assets,
                                                   const Scene& scene,
                                                   const TrackDefinition& track,
                                                   const BlockGraph& blocks) {
    ProjectValidationReport rep;
    const auto& entities = scene.GetEntities();
    rep.entityCount = static_cast<int>(entities.size());
    rep.assetCount = static_cast<int>(assets.size());

    std::unordered_set<uint64_t> ids;
    bool hasVehicle = false;
    bool hasLight = false;
    for (const auto& e : entities) {
        ids.insert(e.id);
        if (e.vehicle.has_value()) hasVehicle = true;
        if (e.light.has_value()) hasLight = true;
    }

    for (const auto& e : entities) {
        if (e.parentId != 0 && !ids.count(e.parentId)) {
            rep.brokenParentCount++;
            rep.errors.push_back("Entity '" + e.name + "' references missing parentId=" + std::to_string(e.parentId));
            rep.passed = false;
        }
    }

    if (!hasVehicle) {
        rep.warnings.push_back("No entity has a VehicleComponent (Play Mode will start without a drivable car).");
    }
    if (!hasLight) {
        rep.warnings.push_back("No LightComponent found in scene.");
    }

    if (!info.rootDir.empty()) {
        fs::path root = PathFromUtf8(info.rootDir);
        std::error_code ec;
        for (const auto& a : assets) {
            fs::path p = root / PathFromUtf8(a.relativeOriginalPath);
            if (!fs::exists(p, ec)) {
                rep.missingAssetFileCount++;
                rep.errors.push_back("Missing original file for asset '" + a.name + "': " + a.relativeOriginalPath);
                rep.passed = false;
            }
            if (a.license.empty()) {
                rep.warnings.push_back("Asset '" + a.name + "' is missing license metadata.");
            }
        }
    }

    auto trackVal = TrackBuilder::Validate(track);
    if (!trackVal.valid) {
        for (const auto& e : trackVal.errors) {
            rep.errors.push_back("Track: " + e);
            rep.passed = false;
        }
    }
    for (const auto& w : trackVal.warnings) rep.warnings.push_back("Track: " + w);

    auto blockVal = blocks.Validate();
    if (!blockVal.valid) {
        for (const auto& e : blockVal.errors) {
            rep.errors.push_back("Blocks: " + e);
            rep.passed = false;
        }
    }
    for (const auto& w : blockVal.warnings) rep.warnings.push_back("Blocks: " + w);

    return rep;
}

int ProjectValidator::RepairBrokenReferences(Scene& scene, Logger& logger) {
    std::unordered_set<uint64_t> ids;
    for (const auto& e : scene.GetEntities()) ids.insert(e.id);

    int fixed = 0;
    for (auto& e : scene.GetEntitiesMut()) {
        if (e.parentId != 0 && (!ids.count(e.parentId) || e.parentId == e.id)) {
            e.parentId = 0;
            fixed++;
        }
    }
    if (fixed > 0) {
        logger.Warn("Validator", "Repaired " + std::to_string(fixed) + " broken parent reference(s) to root");
    }
    return fixed;
}

} // namespace zre
