#include "Core/Exporter.hpp"
#include "Core/Json.hpp"
#include "Core/PathUtil.hpp"

#include <filesystem>
#include <fstream>
#include <iomanip>
#include <sstream>

namespace zre {

namespace fs = std::filesystem;

std::string ExportReport::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["success"] = success;
    j["outputDir"] = outputDir;
    j["manifestChecksum"] = manifestChecksum;
    j["fileCount"] = fileCount;
    JsonValue fa = JsonValue::MakeArray();
    for (const auto& f : exportedFiles) fa.PushBack(f);
    j["exportedFiles"] = std::move(fa);
    JsonValue wa = JsonValue::MakeArray();
    for (const auto& w : warnings) wa.PushBack(w);
    j["warnings"] = std::move(wa);
    j["error"] = error;
    return j.Dump(0);
}

static std::string Fnv1aHex(const std::string& s) {
    uint64_t h = 14695981039346656037ull;
    for (unsigned char c : s) {
        h ^= c;
        h *= 1099511628211ull;
    }
    std::ostringstream oss;
    oss << std::hex << std::setw(16) << std::setfill('0') << h;
    return oss.str();
}

static bool WriteFileUtf8(const fs::path& p, const std::string& text, std::string& err) {
    std::error_code ec;
    fs::create_directories(p.parent_path(), ec);
    if (ec) {
        err = "Failed to create export directory: " + ec.message();
        return false;
    }
    std::ofstream ofs(p, std::ios::binary | std::ios::trunc);
    if (!ofs) {
        err = "Failed to write export file: " + PathToUtf8(p);
        return false;
    }
    ofs.write(text.data(), static_cast<std::streamsize>(text.size()));
    ofs.flush();
    return static_cast<bool>(ofs);
}

ExportReport ProjectExporter::ExportRuntimeBundle(const ProjectInfo& info,
                                                  const std::vector<AssetRecord>& assets,
                                                  const Scene& scene,
                                                  const TrackDefinition& track,
                                                  const EnvironmentSettings& env,
                                                  const TerrainConfig& terrain,
                                                  const RaceConfig& raceCfg,
                                                  const UIScreen& uiScreen,
                                                  const BlockGraph& blockGraph,
                                                  Logger& logger) {
    ExportReport rep;
    if (info.rootDir.empty()) {
        rep.error = "No project is currently loaded";
        return rep;
    }

    auto trackVal = TrackBuilder::Validate(track);
    if (!trackVal.valid) {
        for (const auto& e : trackVal.errors) rep.warnings.push_back("Track: " + e);
    }
    auto blockVal = blockGraph.Validate();
    if (!blockVal.valid) {
        for (const auto& e : blockVal.errors) rep.warnings.push_back("Blocks: " + e);
    }

    fs::path projRoot = PathFromUtf8(info.rootDir);
    fs::path outRoot = projRoot / "Builds" / "RuntimeBundle";
    std::error_code ec;
    fs::remove_all(outRoot, ec);
    fs::create_directories(outRoot, ec);
    if (ec) {
        rep.error = "Unable to prepare Builds/RuntimeBundle: " + ec.message();
        return rep;
    }

    auto writeRel = [&](const std::string& rel, const std::string& data) -> bool {
        std::string err;
        if (!WriteFileUtf8(outRoot / PathFromUtf8(rel), data, err)) {
            rep.error = err;
            return false;
        }
        rep.exportedFiles.push_back(rel);
        return true;
    };

    if (!writeRel("Scenes/MainScene.json", scene.ToJson().Dump(2))) return rep;
    if (!writeRel("Tracks/MainTrack.json", track.ToJson().Dump(2))) return rep;

    JsonValue worldDoc = JsonValue::MakeObject();
    worldDoc["environment"] = env.ToJson();
    worldDoc["terrain"] = terrain.ToJson();
    if (!writeRel("Worlds/Environment.json", worldDoc.Dump(2))) return rep;
    if (!writeRel("Config/RaceConfig.json", raceCfg.ToJson().Dump(2))) return rep;
    if (!writeRel("UI/MainHUD.json", uiScreen.ToJson().Dump(2))) return rep;
    if (!writeRel("Blocks/GameRules.json", blockGraph.ToJson().Dump(2))) return rep;

    // Copy referenced runtime assets (never Cache/ or Backups/) + Attribution manifest
    JsonValue licArr = JsonValue::MakeArray();
    for (const auto& a : assets) {
        fs::path src = projRoot / PathFromUtf8(a.relativeOriginalPath);
        if (fs::exists(src, ec)) {
            std::string relDst = "Assets/" + a.guid + "_" + a.originalFilename;
            fs::path dst = outRoot / PathFromUtf8(relDst);
            fs::create_directories(dst.parent_path(), ec);
            fs::copy_file(src, dst, fs::copy_options::overwrite_existing, ec);
            if (!ec) rep.exportedFiles.push_back(relDst);
        } else {
            rep.warnings.push_back("Missing source file for asset " + a.name);
        }
        JsonValue lj = JsonValue::MakeObject();
        lj["name"] = a.name;
        lj["provider"] = a.sourceProvider;
        lj["sourceUrl"] = a.sourceUrl;
        lj["license"] = a.license;
        lj["attribution"] = a.attribution;
        licArr.PushBack(std::move(lj));
    }
    JsonValue licDoc = JsonValue::MakeObject();
    licDoc["project"] = info.name;
    licDoc["entries"] = std::move(licArr);
    if (!writeRel("Licenses/ATTRIBUTION.json", licDoc.Dump(2))) return rep;

    // Standalone runtime manifest (explicitly excludes editor UI / MCP server)
    JsonValue manifest = JsonValue::MakeObject();
    manifest["product"] = info.name;
    manifest["engineVersion"] = info.engineVersion;
    manifest["graphicsPreset"] = info.graphicsPreset;
    manifest["editorExcluded"] = true;
    manifest["mcpExcluded"] = true;
    manifest["entryScene"] = "Scenes/MainScene.json";
    manifest["entryTrack"] = "Tracks/MainTrack.json";
    manifest["entryUI"] = "UI/MainHUD.json";
    manifest["entryBlocks"] = "Blocks/GameRules.json";
    std::string manifestText = manifest.Dump(2);
    if (!writeRel("RuntimeManifest.json", manifestText)) return rep;

    rep.manifestChecksum = Fnv1aHex(manifestText);
    rep.outputDir = PathToUtf8(outRoot);
    rep.fileCount = static_cast<int>(rep.exportedFiles.size());
    rep.success = true;

    logger.Info("Build", "Exported standalone RuntimeBundle (" + std::to_string(rep.fileCount) +
                " files, checksum=" + rep.manifestChecksum + ")");
    return rep;
}

} // namespace zre
