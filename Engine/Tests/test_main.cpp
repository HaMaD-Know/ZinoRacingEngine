#include "CAPI/zre_c_api.h"
#include "Core/BlockVM.hpp"
#include "Core/CommandStack.hpp"
#include "Core/Exporter.hpp"
#include "Core/GltfLoader.hpp"
#include "Core/Json.hpp"
#include "Core/Math.hpp"
#include "Core/Mesh.hpp"
#include "Core/PathUtil.hpp"
#include "Core/Project.hpp"
#include "Core/RaceManager.hpp"
#include "Core/Scene.hpp"
#include "Core/Track.hpp"
#include "Core/UIScreen.hpp"
#include "Core/World.hpp"

#include <cmath>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <vector>

namespace fs = std::filesystem;

#define CHECK(cond)                                                                      \
    do {                                                                                 \
        if (!(cond)) {                                                                   \
            std::cerr << "CHECK FAILED at line " << __LINE__ << ": " << #cond << "\n";  \
            return 1;                                                                    \
        }                                                                                \
    } while (0)

static void WriteU32LE(std::vector<uint8_t>& buf, uint32_t v) {
    buf.push_back(static_cast<uint8_t>(v & 0xFF));
    buf.push_back(static_cast<uint8_t>((v >> 8) & 0xFF));
    buf.push_back(static_cast<uint8_t>((v >> 16) & 0xFF));
    buf.push_back(static_cast<uint8_t>((v >> 24) & 0xFF));
}

static void WriteF32LE(std::vector<uint8_t>& buf, float f) {
    uint32_t u = 0;
    std::memcpy(&u, &f, 4);
    WriteU32LE(buf, u);
}

static void WriteU16LE(std::vector<uint8_t>& buf, uint16_t v) {
    buf.push_back(static_cast<uint8_t>(v & 0xFF));
    buf.push_back(static_cast<uint8_t>((v >> 8) & 0xFF));
}

static std::vector<uint8_t> BuildTestTriangleGlb() {
    std::vector<uint8_t> bin;
    WriteF32LE(bin, -1.0f); WriteF32LE(bin, 0.0f); WriteF32LE(bin, 0.0f);
    WriteF32LE(bin,  1.0f); WriteF32LE(bin, 0.0f); WriteF32LE(bin, 0.0f);
    WriteF32LE(bin,  0.0f); WriteF32LE(bin, 2.0f); WriteF32LE(bin, 0.0f);
    WriteU16LE(bin, 0); WriteU16LE(bin, 1); WriteU16LE(bin, 2);
    while (bin.size() % 4 != 0) bin.push_back(0);

    std::string json =
        "{"
        "\"asset\":{\"version\":\"2.0\"},"
        "\"buffers\":[{\"byteLength\":" + std::to_string(bin.size()) + "}],"
        "\"bufferViews\":["
        "{\"buffer\":0,\"byteOffset\":0,\"byteLength\":36},"
        "{\"buffer\":0,\"byteOffset\":36,\"byteLength\":6}"
        "],"
        "\"accessors\":["
        "{\"bufferView\":0,\"componentType\":5126,\"count\":3,\"type\":\"VEC3\"},"
        "{\"bufferView\":1,\"componentType\":5123,\"count\":3,\"type\":\"SCALAR\"}"
        "],"
        "\"meshes\":[{\"primitives\":[{\"attributes\":{\"POSITION\":0},\"indices\":1}]}],"
        "\"nodes\":[{\"mesh\":0}],"
        "\"scenes\":[{\"nodes\":[0]}],"
        "\"scene\":0"
        "}";
    while (json.size() % 4 != 0) json.push_back(' ');

    uint32_t totalLen = static_cast<uint32_t>(12 + 8 + json.size() + 8 + bin.size());
    std::vector<uint8_t> glb;
    WriteU32LE(glb, 0x46546C67u);
    WriteU32LE(glb, 2u);
    WriteU32LE(glb, totalLen);
    WriteU32LE(glb, static_cast<uint32_t>(json.size()));
    WriteU32LE(glb, 0x4E4F534Au);
    glb.insert(glb.end(), json.begin(), json.end());
    WriteU32LE(glb, static_cast<uint32_t>(bin.size()));
    WriteU32LE(glb, 0x004E4942u);
    glb.insert(glb.end(), bin.begin(), bin.end());
    return glb;
}

static int TestMathAndPicking() {
    zre::Mat4 trs = zre::Mat4::TRS({3.0f, 4.0f, 5.0f}, {0.0f, 90.0f, 0.0f}, {2.0f, 2.0f, 2.0f});
    zre::Vec3 p = trs.TransformPoint({1.0f, 0.0f, 0.0f});
    CHECK(std::abs(p.x - 3.0f) < 1e-4f);
    CHECK(std::abs(p.y - 4.0f) < 1e-4f);
    CHECK(std::abs(p.z - 3.0f) < 1e-4f);

    zre::Mat4 inv;
    CHECK(trs.Inverse(inv));
    zre::Vec3 back = inv.TransformPoint(p);
    CHECK(std::abs(back.x - 1.0f) < 1e-4f);

    zre::AABB box{{-1, -1, -1}, {1, 1, 1}};
    zre::Ray hitRay{{0, 0, -5}, {0, 0, 1}};
    float t = 0.0f;
    CHECK(zre::IntersectRayAABB(hitRay, box, t));
    CHECK(std::abs(t - 4.0f) < 1e-4f);

    zre::Ray missRay{{5, 5, -5}, {0, 0, 1}};
    CHECK(!zre::IntersectRayAABB(missRay, box, t));
    return 0;
}

static int TestJsonRoundTrip() {
    zre::JsonValue root = zre::JsonValue::MakeObject();
    root["engine"] = "ZRE";
    root["version"] = 2;
    root["ok"] = true;
    zre::JsonValue arr = zre::JsonValue::MakeArray();
    arr.PushBack(1.5);
    arr.PushBack("Cinematic");
    root["items"] = std::move(arr);

    std::string dumped = root.Dump(2);
    zre::JsonValue parsed;
    std::string err;
    CHECK(zre::JsonValue::Parse(dumped, parsed, &err));
    CHECK(parsed.Get("engine").AsString() == "ZRE");
    CHECK(parsed.Get("version").AsInt() == 2);
    return 0;
}

static int TestGltfLoader() {
    auto glb = BuildTestTriangleGlb();
    auto res = zre::GltfLoader::LoadFromGlbBytes(glb.data(), glb.size(), "TriangleTest");
    CHECK(res.success);
    CHECK(res.mesh.vertices.size() == 3);
    CHECK(res.mesh.indices.size() == 3);
    CHECK(std::abs(res.mesh.vertices[0].normal[2]) > 0.9f);

    uint8_t bad[16] = {'F', 'A', 'K', 'E', 2, 0, 0, 0, 16, 0, 0, 0, 0, 0, 0, 0};
    auto badRes = zre::GltfLoader::LoadFromGlbBytes(bad, sizeof(bad), "Fake");
    CHECK(!badRes.success);
    return 0;
}

static int TestTrackAndWorld() {
    auto gp = zre::TrackDefinition::FromPreset("Grand Prix Circuit");
    auto val = zre::TrackBuilder::Validate(gp);
    CHECK(val.valid);
    CHECK(val.lengthMeters > 150.0f);
    CHECK(val.checkpointCount == 8);

    auto mesh = zre::TrackBuilder::GenerateTrackMesh(gp);
    CHECK(!mesh.vertices.empty());
    CHECK(!mesh.indices.empty());

    // Degenerate track should fail validation
    zre::TrackDefinition bad;
    bad.closedLoop = true;
    bad.controlPoints = {{{0, 0, 0}, 10.0f, 0.0f, "Asphalt"}};
    auto badVal = zre::TrackBuilder::Validate(bad);
    CHECK(!badVal.valid);

    // Terrain heightmap determinism
    zre::TerrainConfig tc;
    tc.seed = 99;
    auto tmesh1 = zre::WorldBuilder::GenerateTerrainMesh(tc, gp);
    auto tmesh2 = zre::WorldBuilder::GenerateTerrainMesh(tc, gp);
    CHECK(!tmesh1.vertices.empty());
    CHECK(tmesh1.vertices.size() == tmesh2.vertices.size());
    CHECK(std::abs(tmesh1.vertices[0].pos[1] - tmesh2.vertices[0].pos[1]) < 1e-5f);

    zre::EnvironmentSettings env;
    env.ApplyWeatherPreset("Rain");
    CHECK(env.wetness > 0.8f);
    CHECK(env.fogDensity > 0.3f);
    return 0;
}

static int TestUIAndBlockVM() {
    zre::UIScreen screen = zre::UIScreen::FromTemplate("Modern GT HUD");
    CHECK(screen.widgets.size() >= 6);
    zre::UIScreen decoded;
    CHECK(decoded.FromJson(screen.ToJson()));
    CHECK(decoded.widgets.size() == screen.widgets.size());

    zre::BlockGraph g = zre::BlockGraph::FromRecipe("Lap Bonus & Chime");
    auto val = g.Validate();
    CHECK(val.valid);
    std::string pseudo = g.GeneratePseudocode();
    CHECK(pseudo.find("Non-executable Pseudocode Preview") != std::string::npos);

    zre::BlockVM vm;
    vm.LoadGraph(g);
    auto fx = vm.ExecuteEvent("OnLapComplete", {120.0f, 1, 0, 1});
    CHECK(!fx.haltedByLoopGuard);
    CHECK(fx.audioCues.size() == 1);
    CHECK(fx.audioCues[0] == "lap_chime");

    // Infinite-loop step guard verification
    zre::BlockGraph loopG;
    loopG.nodes = {
        {"e1", "OnRaceStart", "Events", "Start", 0, 0, {}},
        {"a1", "IncrementVar", "Variables", "Inc", 100, 0, {{"var", "x"}, {"amount", "1"}}}
    };
    loopG.connections = {
        {"c1", "e1", "exec", "a1"},
        {"c2", "a1", "exec", "a1"}
    };
    vm.LoadGraph(loopG);
    auto loopFx = vm.ExecuteEvent("OnRaceStart", {});
    CHECK(loopFx.haltedByLoopGuard);
    return 0;
}

static int TestProjectSceneRaceAndExport() {
    fs::path tempRoot = fs::temp_directory_path() / "zre_v2_test_suite";
    std::error_code ec;
    fs::remove_all(tempRoot, ec);
    fs::create_directories(tempRoot, ec);

    fs::path projDir = tempRoot / "DemoRaceV2.zreproj";
    fs::path glbPath = tempRoot / "custom_ramp.glb";
    {
        auto glb = BuildTestTriangleGlb();
        std::ofstream ofs(glbPath, std::ios::binary);
        ofs.write(reinterpret_cast<const char*>(glb.data()), static_cast<std::streamsize>(glb.size()));
    }

    ZREContext* ctx = zre_create();
    CHECK(ctx != nullptr);
    CHECK(zre_project_create(ctx, zre::PathToUtf8(projDir).c_str(), "DemoRaceV2", "Circuit Racing"));

    // Verify Track & World debug & validation via C API
    {
        const char* valStr = zre_track_validate_json(ctx);
        zre::JsonValue val;
        CHECK(zre::JsonValue::Parse(valStr, val));
        zre_free_string(valStr);
        CHECK(val.Get("valid").AsBool());
    }

    // Create cube, transform, undo, redo
    uint64_t cubeId = zre_entity_create_primitive(ctx, "cube", "TestBarrier", 0);
    CHECK(cubeId != 0);
    CHECK(zre_entity_set_transform(ctx, cubeId, 4.0f, 1.0f, 2.0f, 0, 45.0f, 0, 1, 1, 1, true));
    CHECK(zre_undo(ctx));
    CHECK(zre_redo(ctx));

    // Import GLB asset
    const char* importJsonStr = zre_asset_import_file(
        ctx, zre::PathToUtf8(glbPath).c_str(), "My Files", "", "User Owned", "");
    zre::JsonValue imp;
    CHECK(zre::JsonValue::Parse(importJsonStr, imp));
    zre_free_string(importJsonStr);
    CHECK(imp.Get("success").AsBool());
    std::string guid = imp.Get("guid").AsString();

    uint64_t assetEntId = zre_entity_create_from_asset(ctx, guid.c_str(), "RampMesh", 0);
    CHECK(assetEntId != 0);

    // Save project & reopen
    CHECK(zre_project_save(ctx));
    zre_destroy(ctx);

    ZREContext* ctx2 = zre_create();
    CHECK(zre_project_open(ctx2, zre::PathToUtf8(projDir).c_str()));

    // Export standalone runtime bundle & verify
    const char* expStr = zre_project_export_bundle_json(ctx2);
    zre::JsonValue expJ;
    CHECK(zre::JsonValue::Parse(expStr, expJ));
    zre_free_string(expStr);
    CHECK(expJ.Get("success").AsBool());
    CHECK(expJ.Get("fileCount").AsInt() >= 8);
    CHECK(fs::exists(projDir / "Builds/RuntimeBundle/RuntimeManifest.json"));
    CHECK(fs::exists(projDir / "Builds/RuntimeBundle/Licenses/ATTRIBUTION.json"));

    // Multi-car RaceManager: configure 0s countdown, 2 AI cars, step physics, verify AI & player move
    CHECK(zre_race_set_config_json(ctx2, "{\"mode\":\"Circuit Race\",\"totalLaps\":2,\"aiCount\":2,\"aiDifficulty\":0.85,\"countdownSec\":0.0}"));
    CHECK(zre_play_start(ctx2));
    CHECK(zre_play_is_playing(ctx2));
    zre_play_set_input(ctx2, 1.0f, 0.0f, 0.0f, false);
    for (int i = 0; i < 90; ++i) {
        zre_play_step(ctx2, 1.0f / 60.0f);
    }
    const char* telStr = zre_play_get_telemetry_json(ctx2);
    zre::JsonValue tel;
    CHECK(zre::JsonValue::Parse(telStr, tel));
    zre_free_string(telStr);
    CHECK(tel.Get("active").AsBool());
    CHECK(tel.Get("speedKmh").AsFloat() > 25.0f);
    CHECK(tel.Get("standings").AsArray().size() == 3); // 1 player + 2 AI
    // Verify AI car #1 actually moved under shared physics
    CHECK(tel.Get("standings").AsArray()[1].Get("speedKmh").AsFloat() > 15.0f);

    // v0.3.0: Replay recording & scrubbing while active in play session
    CHECK(zre_replay_start(ctx2));
    zre_replay_set_speed(ctx2, 0.5f);
    zre_replay_scrub(ctx2, 0.25f);
    const char* repInfoStr = zre_replay_get_info_json(ctx2);
    zre::JsonValue repInfo;
    CHECK(zre::JsonValue::Parse(repInfoStr, repInfo));
    zre_free_string(repInfoStr);
    CHECK(repInfo.Get("available").AsBool());
    CHECK(repInfo.Get("replaying").AsBool());
    CHECK(repInfo.Get("frameCount").AsInt() >= 2);
    zre_replay_stop(ctx2);

    CHECK(zre_play_stop(ctx2));
    CHECK(!zre_play_is_playing(ctx2));

    // v0.3.0: Verify WebExport was generated alongside RuntimeBundle
    CHECK(fs::exists(projDir / "Builds/WebExport/index.html"));
    CHECK(fs::exists(projDir / "Builds/WebExport/zre_web_player.js"));
    CHECK(fs::exists(projDir / "Builds/WebExport/bundle.json"));

    // v0.3.0: Animation keyframe & scrub
    CHECK(zre_anim_add_keyframe(ctx2, cubeId, 0.0f, "EaseInOut"));
    CHECK(zre_entity_set_transform(ctx2, cubeId, 10.0f, 3.0f, 2.0f, 0, 90.0f, 0, 1, 1, 1, false));
    CHECK(zre_anim_add_keyframe(ctx2, cubeId, 2.0f, "Linear"));
    zre_anim_scrub(ctx2, 1.0f);
    const char* animJsonStr = zre_anim_get_json(ctx2);
    zre::JsonValue animJ;
    CHECK(zre::JsonValue::Parse(animJsonStr, animJ));
    zre_free_string(animJsonStr);
    CHECK(animJ.Get("tracks").AsArray().size() >= 1);

    // v0.3.0: Particle preset, burst & GPU render buffer
    CHECK(zre_particles_load_preset(ctx2, "Boost Flame"));
    zre_particles_burst_preview(ctx2, 0.0f, 1.0f, 0.0f, 16);
    zre_particles_step(ctx2, 0.05f);
    const ZREParticleInstance* pPtr = nullptr;
    uint32_t pCount = 0;
    CHECK(zre_particles_get_render_data(ctx2, &pPtr, &pCount));
    CHECK(pCount >= 16);

    // v0.3.0: Prefab save, list & instantiate
    CHECK(zre_prefab_save(ctx2, cubeId, "TestBarrierPrefab"));
    const char* prefListStr = zre_prefab_list_json(ctx2);
    zre::JsonValue prefList;
    CHECK(zre::JsonValue::Parse(prefListStr, prefList));
    zre_free_string(prefListStr);
    CHECK(prefList.AsArray().size() >= 1);
    uint64_t instId = zre_prefab_instantiate(ctx2, "TestBarrierPrefab");
    CHECK(instId != 0 && instId != cubeId);

    // v0.3.0: Project Validator & Repair
    const char* qaStr = zre_project_validate_json(ctx2);
    zre::JsonValue qaJ;
    CHECK(zre::JsonValue::Parse(qaStr, qaJ));
    zre_free_string(qaStr);
    CHECK(qaJ.Has("passed"));
    CHECK(qaJ.Get("passed").AsBool());
    CHECK(qaJ.Has("errors"));
    CHECK(qaJ.Has("warnings"));
    CHECK(zre_project_repair_references(ctx2) >= 0);

    zre_destroy(ctx2);
    fs::remove_all(tempRoot, ec);
    return 0;
}

int main() {
    if (TestMathAndPicking() != 0) return 1;
    if (TestJsonRoundTrip() != 0) return 1;
    if (TestGltfLoader() != 0) return 1;
    if (TestTrackAndWorld() != 0) return 1;
    if (TestUIAndBlockVM() != 0) return 1;
    if (TestProjectSceneRaceAndExport() != 0) return 1;
    std::cout << "ALL ZRE v0.3.0 CORE TESTS PASSED\n";
    return 0;
}
