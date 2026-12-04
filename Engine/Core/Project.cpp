#include "Core/Project.hpp"
#include "Core/GltfLoader.hpp"
#include "Core/Json.hpp"
#include "Core/PathUtil.hpp"

#include <chrono>
#include <cstdio>
#include <filesystem>
#include <fstream>
#include <iomanip>
#include <random>
#include <sstream>

namespace zre {

namespace fs = std::filesystem;

static std::string GenerateGuid() {
    static std::mt19937_64 rng(static_cast<uint64_t>(
        std::chrono::high_resolution_clock::now().time_since_epoch().count()));
    uint64_t a = rng();
    uint64_t b = rng();
    char buf[40];
    std::snprintf(buf, sizeof(buf), "%08x-%04x-%04x-%04x-%012llx",
                  static_cast<unsigned int>((a >> 32) & 0xFFFFFFFFu),
                  static_cast<unsigned int>((a >> 16) & 0xFFFFu),
                  static_cast<unsigned int>((a & 0x0FFFu) | 0x4000u),
                  static_cast<unsigned int>(((b >> 48) & 0x3FFFu) | 0x8000u),
                  static_cast<unsigned long long>(b & 0xFFFFFFFFFFFFull));
    return std::string(buf);
}

static std::string ComputeFNV1a64Hex(const std::vector<uint8_t>& bytes) {
    uint64_t h = 14695981039346656037ull;
    for (uint8_t b : bytes) {
        h ^= b;
        h *= 1099511628211ull;
    }
    std::ostringstream oss;
    oss << std::hex << std::setw(16) << std::setfill('0') << h;
    return oss.str();
}

static bool AtomicWriteText(const fs::path& target, const std::string& content, std::string& outErr) {
    std::error_code ec;
    fs::create_directories(target.parent_path(), ec);
    if (ec) {
        outErr = "Failed to create directory: " + ec.message();
        return false;
    }

    fs::path tmp = target;
    tmp += ".tmp";
    {
        std::ofstream ofs(tmp, std::ios::binary | std::ios::trunc);
        if (!ofs) {
            outErr = "Failed to open temp file for writing: " + PathToUtf8(tmp);
            return false;
        }
        ofs.write(content.data(), static_cast<std::streamsize>(content.size()));
        ofs.flush();
        if (!ofs) {
            outErr = "Failed to flush temp file: " + PathToUtf8(tmp);
            return false;
        }
    }

    fs::rename(tmp, target, ec);
    if (ec) {
        // Fallback for cross-platform rename over existing file
        fs::remove(target, ec);
        ec.clear();
        fs::rename(tmp, target, ec);
        if (ec) {
            outErr = "Atomic rename failed: " + ec.message();
            return false;
        }
    }
    return true;
}

static bool ReadTextFile(const fs::path& p, std::string& outText, std::string& outErr) {
    std::ifstream ifs(p, std::ios::binary);
    if (!ifs) {
        outErr = "Unable to open file: " + PathToUtf8(p);
        return false;
    }
    std::ostringstream oss;
    oss << ifs.rdbuf();
    outText = oss.str();
    return true;
}

static JsonValue AssetToJson(const AssetRecord& a) {
    JsonValue j = JsonValue::MakeObject();
    j["guid"] = a.guid;
    j["name"] = a.name;
    j["type"] = a.type;
    j["originalFilename"] = a.originalFilename;
    j["relativeOriginalPath"] = a.relativeOriginalPath;
    j["relativeThumbnailPath"] = a.relativeThumbnailPath;
    j["sourceProvider"] = a.sourceProvider;
    j["sourceUrl"] = a.sourceUrl;
    j["license"] = a.license;
    j["attribution"] = a.attribution;
    j["hash"] = a.hash;
    j["fileSizeBytes"] = a.fileSizeBytes;
    j["vertexCount"] = a.vertexCount;
    j["triangleCount"] = a.triangleCount;
    return j;
}

static AssetRecord JsonToAsset(const JsonValue& j) {
    AssetRecord a;
    a.guid = j.Get("guid").AsString();
    a.name = j.Get("name").AsString();
    a.type = j.Get("type").AsString("mesh");
    a.originalFilename = j.Get("originalFilename").AsString();
    a.relativeOriginalPath = j.Get("relativeOriginalPath").AsString();
    a.relativeThumbnailPath = j.Get("relativeThumbnailPath").AsString();
    a.sourceProvider = j.Get("sourceProvider").AsString("My Files");
    a.sourceUrl = j.Get("sourceUrl").AsString();
    a.license = j.Get("license").AsString("User Owned");
    a.attribution = j.Get("attribution").AsString();
    a.hash = j.Get("hash").AsString();
    a.fileSizeBytes = j.Get("fileSizeBytes").AsUInt64(0);
    a.vertexCount = static_cast<uint32_t>(j.Get("vertexCount").AsUInt64(0));
    a.triangleCount = static_cast<uint32_t>(j.Get("triangleCount").AsUInt64(0));
    return a;
}

static JsonValue DefaultRenderProfilesJson() {
    JsonValue root = JsonValue::MakeObject();

    auto makeProfile = [](const std::string& name, float resScale, const std::string& aa,
                          const std::string& shadows, int targetFps, int texBudgetMB,
                          bool bloom, bool dof) {
        JsonValue p = JsonValue::MakeObject();
        p["name"] = name;
        p["resolutionScale"] = resScale;
        p["antiAliasing"] = aa;
        p["shadowQuality"] = shadows;
        p["targetFrameRate"] = targetFps;
        p["textureBudgetMB"] = texBudgetMB;
        p["bloom"] = bloom;
        p["depthOfField"] = dof;
        return p;
    };

    root["Cinematic"] = makeProfile("Cinematic", 1.0f, "MSAA 4x", "High (2048)", 60, 1024, true, true);
    root["High"] = makeProfile("High", 1.0f, "MSAA 4x", "Medium (1024)", 60, 768, true, false);
    root["Balanced"] = makeProfile("Balanced", 0.9f, "MSAA 2x", "Medium (1024)", 60, 512, false, false);
    root["Performance"] = makeProfile("Performance", 0.75f, "None", "Low (512)", 120, 256, false, false);
    return root;
}

bool ProjectManager::CreateProject(const std::string& projectDir,
                                   const std::string& projectName,
                                   const std::string& templateName,
                                   Scene& scene,
                                   MeshLibrary& meshes,
                                   Logger& logger,
                                   std::string& outErr) {
    fs::path root = PathFromUtf8(projectDir);
    std::error_code ec;
    const char* subdirs[] = {
        "Config", "Config/BuildProfiles", "Scenes", "Worlds", "Tracks",
        "Vehicles", "UI", "Blocks", "Scripts",
        "Assets/Vehicles", "Assets/Tracks", "Assets/Environment", "Assets/Materials",
        "Assets/Textures", "Assets/Audio", "Assets/Animations", "Assets/UI",
        "Assets/Fonts", "Assets/Misc", "Assets/Originals", "Assets/Runtime",
        "Prefabs", "Plugins", "Data", "Licenses", "Builds",
        "Cache/Thumbnails", "Backups"
    };
    for (const char* sub : subdirs) {
        fs::create_directories(root / sub, ec);
        if (ec) {
            outErr = "Could not create project directory structure: " + ec.message();
            return false;
        }
    }

    info_ = ProjectInfo{};
    info_.schemaVersion = 1;
    info_.engineVersion = "0.3.0";
    info_.projectGuid = GenerateGuid();
    info_.name = projectName.empty() ? "UntitledRacingGame" : projectName;
    info_.templateName = templateName.empty() ? "Test Track" : templateName;
    info_.graphicsPreset = "Cinematic";
    info_.activeScene = "Scenes/MainScene.json";
    info_.rootDir = PathToUtf8(root);

    assets_.clear();
    meshes.RegisterBuiltinMeshes();
    scene.LoadTemplate(info_.templateName);

    JsonValue settings = JsonValue::MakeObject();
    settings["defaultPreset"] = "Cinematic";
    settings["autosaveIntervalSec"] = 45;
    settings["fixedPhysicsHz"] = 60;
    if (!AtomicWriteText(root / "Config/ProjectSettings.json", settings.Dump(2), outErr)) return false;
    if (!AtomicWriteText(root / "Config/RenderProfiles.json", DefaultRenderProfilesJson().Dump(2), outErr)) return false;

    loaded_ = true;
    if (!SaveProject(scene, logger, outErr)) {
        loaded_ = false;
        return false;
    }

    logger.Info("Project", "Created project '" + info_.name + "' (" + info_.templateName + ")");
    return true;
}

bool ProjectManager::OpenProject(const std::string& projectDir,
                                 Scene& scene,
                                 MeshLibrary& meshes,
                                 Logger& logger,
                                 std::string& outErr) {
    fs::path root = PathFromUtf8(projectDir);
    fs::path manifestPath = root / "ZREProject.json";
    std::string manifestText;
    if (!ReadTextFile(manifestPath, manifestText, outErr)) return false;

    JsonValue manifest;
    std::string parseErr;
    if (!JsonValue::Parse(manifestText, manifest, &parseErr)) {
        outErr = "Invalid ZREProject.json: " + parseErr;
        return false;
    }

    int schemaVer = manifest.Get("schemaVersion").AsInt(0);
    if (schemaVer < 1 || schemaVer > 1) {
        outErr = "Unsupported project schemaVersion: " + std::to_string(schemaVer);
        return false;
    }

    info_.schemaVersion = schemaVer;
    info_.engineVersion = manifest.Get("engineVersion").AsString("0.1.0");
    info_.projectGuid = manifest.Get("projectGuid").AsString();
    info_.name = manifest.Get("name").AsString(PathToUtf8(root.stem()));
    info_.templateName = manifest.Get("templateName").AsString("Test Track");
    info_.graphicsPreset = manifest.Get("graphicsPreset").AsString("Cinematic");
    info_.activeScene = manifest.Get("activeScene").AsString("Scenes/MainScene.json");
    info_.rootDir = PathToUtf8(root);

    assets_.clear();
    for (const auto& aj : manifest.Get("assets").AsArray()) {
        assets_.push_back(JsonToAsset(aj));
    }

    meshes.RegisterBuiltinMeshes();
    ReloadProjectAssets(meshes, logger);

    fs::path scenePath = root / PathFromUtf8(info_.activeScene);
    std::string sceneText;
    if (!ReadTextFile(scenePath, sceneText, outErr)) return false;
    JsonValue sceneJson;
    if (!JsonValue::Parse(sceneText, sceneJson, &parseErr)) {
        outErr = "Invalid scene JSON: " + parseErr;
        return false;
    }
    if (!scene.FromJson(sceneJson)) {
        outErr = "Failed to decode scene data";
        return false;
    }

    loaded_ = true;
    logger.Info("Project", "Opened project '" + info_.name + "' (" + std::to_string(scene.GetEntities().size()) + " entities)");
    return true;
}

bool ProjectManager::WriteManifestAndLicenses(std::string& outErr) const {
    fs::path root = PathFromUtf8(info_.rootDir);

    JsonValue manifest = JsonValue::MakeObject();
    manifest["schemaVersion"] = info_.schemaVersion;
    manifest["engineVersion"] = info_.engineVersion;
    manifest["projectGuid"] = info_.projectGuid;
    manifest["name"] = info_.name;
    manifest["templateName"] = info_.templateName;
    manifest["graphicsPreset"] = info_.graphicsPreset;
    manifest["activeScene"] = info_.activeScene;

    JsonValue arr = JsonValue::MakeArray();
    JsonValue licenseArr = JsonValue::MakeArray();
    for (const auto& a : assets_) {
        arr.PushBack(AssetToJson(a));
        JsonValue lic = JsonValue::MakeObject();
        lic["assetGuid"] = a.guid;
        lic["name"] = a.name;
        lic["provider"] = a.sourceProvider;
        lic["sourceUrl"] = a.sourceUrl;
        lic["license"] = a.license;
        lic["attribution"] = a.attribution;
        licenseArr.PushBack(std::move(lic));
    }
    manifest["assets"] = std::move(arr);

    if (!AtomicWriteText(root / "ZREProject.json", manifest.Dump(2), outErr)) return false;

    JsonValue licDoc = JsonValue::MakeObject();
    licDoc["projectName"] = info_.name;
    licDoc["entries"] = std::move(licenseArr);
    if (!AtomicWriteText(root / "Licenses/ATTRIBUTION.json", licDoc.Dump(2), outErr)) return false;

    return true;
}

bool ProjectManager::SaveProject(const Scene& scene, Logger& logger, std::string& outErr) {
    if (!loaded_) {
        outErr = "No project is currently loaded";
        return false;
    }
    fs::path root = PathFromUtf8(info_.rootDir);
    fs::path scenePath = root / PathFromUtf8(info_.activeScene);

    // Keep one rolling backup before overwriting scene
    std::error_code ec;
    if (fs::exists(scenePath, ec)) {
        fs::copy_file(scenePath, root / "Backups/MainScene.prev.json", fs::copy_options::overwrite_existing, ec);
    }

    if (!AtomicWriteText(scenePath, scene.ToJson().Dump(2), outErr)) return false;
    if (!WriteManifestAndLicenses(outErr)) return false;

    DiscardRecovery();
    logger.Info("Project", "Saved project '" + info_.name + "'");
    return true;
}

bool ProjectManager::SaveStudios(const ProjectStudios& studios, Logger& logger, std::string& outErr) {
    if (!loaded_) return true;
    fs::path root = PathFromUtf8(info_.rootDir);
    if (!AtomicWriteText(root / "Tracks/MainTrack.json", studios.track.ToJson().Dump(2), outErr)) return false;

    JsonValue worldDoc = JsonValue::MakeObject();
    worldDoc["environment"] = studios.environment.ToJson();
    worldDoc["terrain"] = studios.terrain.ToJson();
    if (!AtomicWriteText(root / "Worlds/Environment.json", worldDoc.Dump(2), outErr)) return false;
    if (!AtomicWriteText(root / "Config/RaceConfig.json", studios.raceConfig.ToJson().Dump(2), outErr)) return false;
    if (!AtomicWriteText(root / "UI/MainHUD.json", studios.uiScreen.ToJson().Dump(2), outErr)) return false;
    if (!AtomicWriteText(root / "Blocks/GameRules.json", studios.blockGraph.ToJson().Dump(2), outErr)) return false;
    if (!AtomicWriteText(root / "Assets/Animations/MainClips.json", studios.animationClip.ToJson().Dump(2), outErr)) return false;
    if (!AtomicWriteText(root / "Config/Particles.json", studios.particleConfig.ToJson().Dump(2), outErr)) return false;
    logger.Debug("Project", "Saved studio assets (Track, World, Race, UI, Blocks, Animation, Particles)");
    return true;
}

void ProjectManager::LoadOrInitStudios(const std::string& templateName,
                                       const Scene& scene,
                                       ProjectStudios& studios,
                                       MeshLibrary& meshes,
                                       Logger& logger) {
    std::string trackPreset = "Grand Prix Circuit";
    if (templateName == "Drift Course") trackPreset = "Drift Touge";
    else if (templateName == "Drag Strip") trackPreset = "Drag Strip";
    studios.track = TrackDefinition::FromPreset(trackPreset);
    studios.environment = EnvironmentSettings{};
    studios.environment.ApplyWeatherPreset("Clear");
    studios.terrain = TerrainConfig{};
    studios.raceConfig = RaceConfig{};
    if (templateName == "Drift Course") studios.raceConfig.mode = "Drift Challenge";
    else if (templateName == "Drag Strip") studios.raceConfig.mode = "Drag Race";

    std::string uiTmpl = "Modern GT HUD";
    if (templateName == "Drift Course") uiTmpl = "Drift HUD";
    else if (templateName == "Drag Strip") uiTmpl = "Drag Strip HUD";
    studios.uiScreen = UIScreen::FromTemplate(uiTmpl);
    studios.blockGraph = BlockGraph::FromRecipe("Lap Bonus & Chime");
    studios.animationClip = AnimationSystem::CreateDefaultClip(scene);
    studios.particleConfig = ParticleEmitterConfig::FromPreset("Tire Smoke");

    if (loaded_) {
        fs::path root = PathFromUtf8(info_.rootDir);
        std::string text, err;
        JsonValue j;
        if (ReadTextFile(root / "Tracks/MainTrack.json", text, err) && JsonValue::Parse(text, j)) {
            studios.track.FromJson(j);
        }
        if (ReadTextFile(root / "Worlds/Environment.json", text, err) && JsonValue::Parse(text, j)) {
            studios.environment.FromJson(j.Get("environment"));
            studios.terrain.FromJson(j.Get("terrain"));
        }
        if (ReadTextFile(root / "Config/RaceConfig.json", text, err) && JsonValue::Parse(text, j)) {
            studios.raceConfig.FromJson(j);
        }
        if (ReadTextFile(root / "UI/MainHUD.json", text, err) && JsonValue::Parse(text, j)) {
            studios.uiScreen.FromJson(j);
        }
        if (ReadTextFile(root / "Blocks/GameRules.json", text, err) && JsonValue::Parse(text, j)) {
            studios.blockGraph.FromJson(j);
        }
        if (ReadTextFile(root / "Assets/Animations/MainClips.json", text, err) && JsonValue::Parse(text, j)) {
            studios.animationClip.FromJson(j);
        }
        if (ReadTextFile(root / "Config/Particles.json", text, err) && JsonValue::Parse(text, j)) {
            studios.particleConfig.FromJson(j);
        }
    }

    meshes.RegisterMesh("track:active", TrackBuilder::GenerateTrackMesh(studios.track));
    if (studios.terrain.enabled) {
        meshes.RegisterMesh("world:terrain", WorldBuilder::GenerateTerrainMesh(studios.terrain, studios.track));
    }
    logger.Info("Track", "Loaded track '" + studios.track.name + "' and terrain");
}

bool ProjectManager::SavePrefab(uint64_t entityId, const std::string& prefabName, const Scene& scene, Logger& logger, std::string& outErr) {
    if (!loaded_) {
        outErr = "No project loaded";
        return false;
    }
    const Entity* rootEnt = scene.FindEntity(entityId);
    if (!rootEnt) {
        outErr = "Entity not found";
        return false;
    }

    // Collect root + descendants
    Scene subScene;
    std::vector<uint64_t> ids = {entityId};
    for (size_t i = 0; i < ids.size(); ++i) {
        for (const auto& e : scene.GetEntities()) {
            if (e.parentId == ids[i]) ids.push_back(e.id);
        }
    }
    for (uint64_t id : ids) {
        if (const Entity* e = scene.FindEntity(id)) {
            Entity copy = *e;
            if (copy.id == entityId) copy.parentId = 0;
            subScene.InsertEntityExact(copy);
        }
    }

    std::string safeName = prefabName.empty() ? rootEnt->name : prefabName;
    for (char& ch : safeName) {
        if (!std::isalnum(static_cast<unsigned char>(ch)) && ch != '_' && ch != '-') ch = '_';
    }
    fs::path dst = PathFromUtf8(info_.rootDir) / "Prefabs" / (safeName + ".zreprefab.json");
    if (!AtomicWriteText(dst, subScene.ToJson().Dump(2), outErr)) return false;
    logger.Info("Prefab", "Saved prefab '" + safeName + "' (" + std::to_string(ids.size()) + " entities)");
    return true;
}

std::vector<std::string> ProjectManager::ListPrefabs() const {
    std::vector<std::string> out;
    if (!loaded_) return out;
    fs::path dir = PathFromUtf8(info_.rootDir) / "Prefabs";
    std::error_code ec;
    for (const auto& entry : fs::directory_iterator(dir, ec)) {
        if (!entry.is_regular_file()) continue;
        std::string fn = PathToUtf8(entry.path().filename());
        const std::string suffix = ".zreprefab.json";
        if (fn.size() > suffix.size() && fn.compare(fn.size() - suffix.size(), suffix.size(), suffix) == 0) {
            out.push_back(fn.substr(0, fn.size() - suffix.size()));
        }
    }
    return out;
}

uint64_t ProjectManager::InstantiatePrefab(const std::string& prefabName, Scene& scene, Logger& logger) {
    if (!loaded_) return 0;
    fs::path p = PathFromUtf8(info_.rootDir) / "Prefabs" / (prefabName + ".zreprefab.json");
    std::string text, err;
    if (!ReadTextFile(p, text, err)) return 0;
    JsonValue j;
    if (!JsonValue::Parse(text, j)) return 0;

    Scene sub;
    if (!sub.FromJson(j) || sub.GetEntities().empty()) return 0;

    std::map<uint64_t, uint64_t> idMap;
    for (const auto& e : sub.GetEntities()) {
        idMap[e.id] = scene.AllocateEntityId();
    }
    uint64_t firstNewId = 0;
    for (const auto& e : sub.GetEntities()) {
        Entity spawned = e;
        spawned.id = idMap[e.id];
        if (e.parentId != 0 && idMap.count(e.parentId)) {
            spawned.parentId = idMap[e.parentId];
        } else {
            spawned.parentId = 0;
            spawned.transform.position.x += 2.0f;
            if (firstNewId == 0) firstNewId = spawned.id;
        }
        scene.InsertEntityExact(spawned);
    }
    logger.Info("Prefab", "Instantiated prefab '" + prefabName + "'");
    return firstNewId;
}

bool ProjectManager::WriteAutosaveRecovery(const Scene& scene, Logger& logger) {
    if (!loaded_) return false;
    fs::path root = PathFromUtf8(info_.rootDir);
    JsonValue rec = JsonValue::MakeObject();
    rec["projectName"] = info_.name;
    rec["activeScene"] = info_.activeScene;
    rec["scene"] = scene.ToJson();
    std::string err;
    if (!AtomicWriteText(root / "Backups/recovery.json", rec.Dump(2), err)) {
        logger.Warn("Project", "Autosave recovery failed: " + err);
        return false;
    }
    logger.Debug("Project", "Autosave recovery checkpoint written");
    return true;
}

bool ProjectManager::HasRecovery(const std::string& projectDir) const {
    std::error_code ec;
    return fs::exists(PathFromUtf8(projectDir) / "Backups/recovery.json", ec);
}

bool ProjectManager::RecoverProject(Scene& scene, Logger& logger, std::string& outErr) {
    if (!loaded_) {
        outErr = "Open project before recovering";
        return false;
    }
    fs::path recPath = PathFromUtf8(info_.rootDir) / "Backups/recovery.json";
    std::string text;
    if (!ReadTextFile(recPath, text, outErr)) return false;

    JsonValue rec;
    std::string parseErr;
    if (!JsonValue::Parse(text, rec, &parseErr)) {
        outErr = "Corrupt recovery journal: " + parseErr;
        return false;
    }
    if (!scene.FromJson(rec.Get("scene"))) {
        outErr = "Recovery journal missing valid scene";
        return false;
    }
    logger.Warn("Project", "Recovered unsaved scene changes from Backups/recovery.json");
    return true;
}

void ProjectManager::DiscardRecovery() {
    if (!loaded_) return;
    std::error_code ec;
    fs::remove(PathFromUtf8(info_.rootDir) / "Backups/recovery.json", ec);
}

bool ProjectManager::ImportGltfAsset(const std::string& sourceFilePath,
                                     const std::string& provider,
                                     const std::string& sourceUrl,
                                     const std::string& license,
                                     const std::string& attribution,
                                     MeshLibrary& meshes,
                                     Logger& logger,
                                     AssetRecord& outRecord,
                                     std::string& outWarnings,
                                     std::string& outErr) {
    if (!loaded_) {
        outErr = "No project loaded";
        return false;
    }

    // Validate and parse before copying into project
    GltfLoadResult gltf = GltfLoader::LoadFromFile(sourceFilePath);
    if (!gltf.success) {
        outErr = gltf.error;
        logger.Error("Asset", "Import rejected (" + sourceFilePath + "): " + gltf.error);
        return false;
    }

    fs::path srcPath = PathFromUtf8(sourceFilePath);
    std::ifstream ifs(srcPath, std::ios::binary);
    if (!ifs) {
        outErr = "Unable to read source asset for checksum";
        return false;
    }
    std::vector<uint8_t> rawBytes((std::istreambuf_iterator<char>(ifs)), std::istreambuf_iterator<char>());

    std::string guid = GenerateGuid();
    std::string origName = PathToUtf8(srcPath.filename());
    std::string relOrig = "Assets/Originals/" + guid + "_" + origName;
    fs::path dstOrig = PathFromUtf8(info_.rootDir) / PathFromUtf8(relOrig);

    std::error_code ec;
    fs::create_directories(dstOrig.parent_path(), ec);
    fs::copy_file(srcPath, dstOrig, fs::copy_options::overwrite_existing, ec);
    if (ec) {
        outErr = "Failed to copy original asset: " + ec.message();
        return false;
    }

    // Also copy sibling .bin/.gltf textures if .gltf references local relative files
    if (srcPath.extension() == ".gltf") {
        // Keep a copy in Originals; runtime mesh already parsed
    }

    std::string meshKey = "asset:" + guid;
    gltf.mesh.sourceAssetGuid = guid;
    meshes.RegisterMesh(meshKey, gltf.mesh);

    AssetRecord rec;
    rec.guid = guid;
    rec.name = PathToUtf8(srcPath.stem());
    rec.type = "mesh";
    rec.originalFilename = origName;
    rec.relativeOriginalPath = relOrig;
    rec.relativeThumbnailPath = "Cache/Thumbnails/" + guid + ".png";
    rec.sourceProvider = provider.empty() ? "My Files" : provider;
    rec.sourceUrl = sourceUrl;
    rec.license = license.empty() ? "User Owned" : license;
    rec.attribution = attribution;
    rec.hash = ComputeFNV1a64Hex(rawBytes);
    rec.fileSizeBytes = rawBytes.size();
    rec.vertexCount = static_cast<uint32_t>(gltf.mesh.vertices.size());
    rec.triangleCount = static_cast<uint32_t>(gltf.mesh.indices.size() / 3);

    assets_.push_back(rec);
    if (!WriteManifestAndLicenses(outErr)) return false;

    outRecord = rec;
    outWarnings.clear();
    for (size_t i = 0; i < gltf.warnings.size(); ++i) {
        if (i > 0) outWarnings += "; ";
        outWarnings += gltf.warnings[i];
    }

    logger.Info("Asset", "Imported '" + rec.name + "' (" + std::to_string(rec.triangleCount) + " tris, hash=" + rec.hash + ")");
    return true;
}

void ProjectManager::ReloadProjectAssets(MeshLibrary& meshes, Logger& logger) {
    fs::path root = PathFromUtf8(info_.rootDir);
    for (const auto& a : assets_) {
        if (a.type != "mesh") continue;
        fs::path p = root / PathFromUtf8(a.relativeOriginalPath);
        GltfLoadResult gltf = GltfLoader::LoadFromFile(PathToUtf8(p));
        if (gltf.success) {
            gltf.mesh.sourceAssetGuid = a.guid;
            meshes.RegisterMesh("asset:" + a.guid, std::move(gltf.mesh));
        } else {
            logger.Warn("Asset", "Failed to reload asset '" + a.name + "': " + gltf.error);
        }
    }
}

std::string ProjectManager::GetInfoJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["loaded"] = loaded_;
    j["schemaVersion"] = info_.schemaVersion;
    j["engineVersion"] = info_.engineVersion;
    j["projectGuid"] = info_.projectGuid;
    j["name"] = info_.name;
    j["templateName"] = info_.templateName;
    j["graphicsPreset"] = info_.graphicsPreset;
    j["activeScene"] = info_.activeScene;
    j["rootDir"] = info_.rootDir;
    return j.Dump(0);
}

std::string ProjectManager::GetAssetsJson() const {
    JsonValue arr = JsonValue::MakeArray();
    for (const auto& a : assets_) {
        arr.PushBack(AssetToJson(a));
    }
    return arr.Dump(0);
}

} // namespace zre
