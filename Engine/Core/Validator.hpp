#pragma once

#include "Core/BlockVM.hpp"
#include "Core/Project.hpp"
#include "Core/Scene.hpp"
#include "Core/Track.hpp"

#include <string>
#include <vector>

namespace zre {

struct ProjectValidationReport {
    bool passed = true;
    int entityCount = 0;
    int assetCount = 0;
    int brokenParentCount = 0;
    int missingAssetFileCount = 0;
    std::vector<std::string> errors;
    std::vector<std::string> warnings;

    std::string ToJson() const;
};

class ProjectValidator {
public:
    static ProjectValidationReport Validate(const ProjectInfo& info,
                                            const std::vector<AssetRecord>& assets,
                                            const Scene& scene,
                                            const TrackDefinition& track,
                                            const BlockGraph& blocks);

    static int RepairBrokenReferences(Scene& scene, Logger& logger);
};

} // namespace zre
