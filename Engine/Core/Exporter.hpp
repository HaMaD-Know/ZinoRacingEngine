#pragma once

#include "Core/Animation.hpp"
#include "Core/BlockVM.hpp"
#include "Core/Logger.hpp"
#include "Core/Particles.hpp"
#include "Core/Project.hpp"
#include "Core/RaceManager.hpp"
#include "Core/Scene.hpp"
#include "Core/Track.hpp"
#include "Core/UIScreen.hpp"
#include "Core/World.hpp"

#include <string>
#include <vector>

namespace zre {

struct ExportReport {
    bool success = false;
    std::string outputDir;
    std::string webExportDir;
    std::string manifestChecksum;
    int fileCount = 0;
    std::vector<std::string> exportedFiles;
    std::vector<std::string> warnings;
    std::string error;
    std::string ToJson() const;
};

class ProjectExporter {
public:
    static ExportReport ExportRuntimeBundle(const ProjectInfo& info,
                                            const std::vector<AssetRecord>& assets,
                                            const Scene& scene,
                                            const TrackDefinition& track,
                                            const EnvironmentSettings& env,
                                            const TerrainConfig& terrain,
                                            const RaceConfig& raceCfg,
                                            const UIScreen& uiScreen,
                                            const BlockGraph& blockGraph,
                                            const AnimationClip& animClip,
                                            const ParticleEmitterConfig& particleCfg,
                                            Logger& logger);
};

} // namespace zre
