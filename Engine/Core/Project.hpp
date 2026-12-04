#pragma once

#include "Core/Animation.hpp"
#include "Core/BlockVM.hpp"
#include "Core/Logger.hpp"
#include "Core/Mesh.hpp"
#include "Core/Particles.hpp"
#include "Core/RaceManager.hpp"
#include "Core/Scene.hpp"
#include "Core/Track.hpp"
#include "Core/UIScreen.hpp"
#include "Core/World.hpp"

#include <cstdint>
#include <string>
#include <vector>

namespace zre {

struct AssetRecord {
    std::string guid;
    std::string name;
    std::string type = "mesh"; // mesh, texture, audio
    std::string originalFilename;
    std::string relativeOriginalPath;
    std::string relativeThumbnailPath;
    std::string sourceProvider = "My Files";
    std::string sourceUrl;
    std::string license = "User Owned";
    std::string attribution;
    std::string hash;
    uint64_t fileSizeBytes = 0;
    uint32_t vertexCount = 0;
    uint32_t triangleCount = 0;
};

struct ProjectInfo {
    int schemaVersion = 1;
    std::string engineVersion = "0.3.0";
    std::string projectGuid;
    std::string name = "UntitledRacingGame";
    std::string templateName = "Test Track";
    std::string graphicsPreset = "Cinematic";
    std::string activeScene = "Scenes/MainScene.json";
    std::string rootDir;
};

struct ProjectStudios {
    TrackDefinition track;
    EnvironmentSettings environment;
    TerrainConfig terrain;
    RaceConfig raceConfig;
    UIScreen uiScreen;
    BlockGraph blockGraph;
    AnimationClip animationClip;
    ParticleEmitterConfig particleConfig;
};

class ProjectManager {
public:
    bool CreateProject(const std::string& projectDir,
                       const std::string& projectName,
                       const std::string& templateName,
                       Scene& scene,
                       MeshLibrary& meshes,
                       Logger& logger,
                       std::string& outErr);

    bool OpenProject(const std::string& projectDir,
                     Scene& scene,
                     MeshLibrary& meshes,
                     Logger& logger,
                     std::string& outErr);

    bool SaveProject(const Scene& scene, Logger& logger, std::string& outErr);
    bool SaveStudios(const ProjectStudios& studios, Logger& logger, std::string& outErr);
    void LoadOrInitStudios(const std::string& templateName, const Scene& scene, ProjectStudios& studios, MeshLibrary& meshes, Logger& logger);
    bool SavePrefab(uint64_t entityId, const std::string& prefabName, const Scene& scene, Logger& logger, std::string& outErr);
    std::vector<std::string> ListPrefabs() const;
    uint64_t InstantiatePrefab(const std::string& prefabName, Scene& scene, Logger& logger);
    bool WriteAutosaveRecovery(const Scene& scene, Logger& logger);
    bool HasRecovery(const std::string& projectDir) const;
    bool RecoverProject(Scene& scene, Logger& logger, std::string& outErr);
    void DiscardRecovery();

    bool ImportGltfAsset(const std::string& sourceFilePath,
                         const std::string& provider,
                         const std::string& sourceUrl,
                         const std::string& license,
                         const std::string& attribution,
                         MeshLibrary& meshes,
                         Logger& logger,
                         AssetRecord& outRecord,
                         std::string& outWarnings,
                         std::string& outErr);

    bool IsLoaded() const { return loaded_; }
    const ProjectInfo& GetInfo() const { return info_; }
    void SetGraphicsPreset(const std::string& preset) { info_.graphicsPreset = preset; }
    const std::vector<AssetRecord>& GetAssets() const { return assets_; }

    std::string GetInfoJson() const;
    std::string GetAssetsJson() const;

private:
    bool loaded_ = false;
    ProjectInfo info_;
    std::vector<AssetRecord> assets_;

    bool WriteManifestAndLicenses(std::string& outErr) const;
    void ReloadProjectAssets(MeshLibrary& meshes, Logger& logger);
};

} // namespace zre
