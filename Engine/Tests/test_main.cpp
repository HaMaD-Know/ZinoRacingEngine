#include "CAPI/zre_c_api.h"
#include "Core/CommandStack.hpp"
#include "Core/GltfLoader.hpp"
#include "Core/Json.hpp"
#include "Core/Math.hpp"
#include "Core/Mesh.hpp"
#include "Core/PathUtil.hpp"
#include "Core/Project.hpp"
#include "Core/Scene.hpp"
#include "Core/VehicleRuntime.hpp"

#include <cassert>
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
    // 3 vertices (9 floats = 36 bytes) + 3 uint16 indices (6 bytes) -> padded to 44 bytes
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
    WriteU32LE(glb, 0x46546C67u); // glTF
    WriteU32LE(glb, 2u);
    WriteU32LE(glb, totalLen);
    WriteU32LE(glb, static_cast<uint32_t>(json.size()));
    WriteU32LE(glb, 0x4E4F534Au); // JSON
    glb.insert(glb.end(), json.begin(), json.end());
    WriteU32LE(glb, static_cast<uint32_t>(bin.size()));
    WriteU32LE(glb, 0x004E4942u); // BIN\0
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
    CHECK(std::abs(back.y - 0.0f) < 1e-4f);
    CHECK(std::abs(back.z - 0.0f) < 1e-4f);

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
    root["version"] = 1;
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
    CHECK(parsed.Get("version").AsInt() == 1);
    CHECK(parsed.Get("ok").AsBool() == true);
    CHECK(parsed.Get("items").AsArray().size() == 2);
    CHECK(parsed.Get("items").AsArray()[1].AsString() == "Cinematic");
    return 0;
}

static int TestGltfLoader() {
    auto glb = BuildTestTriangleGlb();
    auto res = zre::GltfLoader::LoadFromGlbBytes(glb.data(), glb.size(), "TriangleTest");
    CHECK(res.success);
    CHECK(res.mesh.vertices.size() == 3);
    CHECK(res.mesh.indices.size() == 3);
    CHECK(res.mesh.bounds.IsValid());
    CHECK(std::abs(res.mesh.bounds.max.y - 2.0f) < 1e-4f);
    // Flat normal auto-generated
    CHECK(std::abs(res.mesh.vertices[0].normal[2]) > 0.9f);

    // Corrupt magic rejection
    uint8_t bad[16] = {'F', 'A', 'K', 'E', 2, 0, 0, 0, 16, 0, 0, 0, 0, 0, 0, 0};
    auto badRes = zre::GltfLoader::LoadFromGlbBytes(bad, sizeof(bad), "Fake");
    CHECK(!badRes.success);
    return 0;
}

static int TestProjectSceneUndoImportAndPlay() {
    fs::path tempRoot = fs::temp_directory_path() / "zre_test_project_suite";
    std::error_code ec;
    fs::remove_all(tempRoot, ec);
    fs::create_directories(tempRoot, ec);

    fs::path projDir = tempRoot / "DemoRace.zreproj";
    fs::path glbPath = tempRoot / "custom_ramp.glb";
    {
        auto glb = BuildTestTriangleGlb();
        std::ofstream ofs(glbPath, std::ios::binary);
        ofs.write(reinterpret_cast<const char*>(glb.data()), static_cast<std::streamsize>(glb.size()));
    }

    ZREContext* ctx = zre_create();
    CHECK(ctx != nullptr);
    CHECK(zre_project_create(ctx, zre::PathToUtf8(projDir).c_str(), "DemoRace", "Test Track"));

    // Verify default preset is Cinematic
    {
        const char* infoStr = zre_project_get_info_json(ctx);
        zre::JsonValue info;
        CHECK(zre::JsonValue::Parse(infoStr, info));
        zre_free_string(infoStr);
        CHECK(info.Get("graphicsPreset").AsString() == "Cinematic");
    }

    // Create cube, transform, undo, redo
    uint64_t cubeId = zre_entity_create_primitive(ctx, "cube", "TestBarrier", 0);
    CHECK(cubeId != 0);
    CHECK(zre_entity_set_transform(ctx, cubeId, 4.0f, 1.0f, 2.0f, 0, 45.0f, 0, 1, 1, 1, true));
    CHECK(zre_can_undo(ctx));
    CHECK(zre_undo(ctx)); // undoes transform
    {
        const char* ej = zre_entity_get_json(ctx, cubeId);
        zre::JsonValue e;
        CHECK(zre::JsonValue::Parse(ej, e));
        zre_free_string(ej);
        CHECK(std::abs(e.Get("transform").Get("position").AsArray()[0].AsFloat() - 0.0f) < 1e-4f);
    }
    CHECK(zre_redo(ctx)); // redoes transform

    // Import real GLB asset and place it in scene
    const char* importJsonStr = zre_asset_import_file(
        ctx, zre::PathToUtf8(glbPath).c_str(), "My Files", "", "User Owned", "");
    zre::JsonValue imp;
    CHECK(zre::JsonValue::Parse(importJsonStr, imp));
    zre_free_string(importJsonStr);
    CHECK(imp.Get("success").AsBool());
    std::string guid = imp.Get("guid").AsString();
    CHECK(!guid.empty());

    uint64_t assetEntId = zre_entity_create_from_asset(ctx, guid.c_str(), "RampMesh", 0);
    CHECK(assetEntId != 0);

    // Verify mesh render view is retrievable
    ZREMeshView mv{};
    std::string meshKey = "asset:" + guid;
    CHECK(zre_mesh_get_render_data(ctx, meshKey.c_str(), &mv));
    CHECK(mv.vertexCount == 3);
    CHECK(mv.indexCount == 3);

    // Autosave recovery test
    CHECK(zre_project_autosave(ctx));
    CHECK(zre_project_has_recovery(ctx, zre::PathToUtf8(projDir).c_str()));

    // Save project & reopen in a fresh context
    CHECK(zre_project_save(ctx));
    CHECK(!zre_project_has_recovery(ctx, zre::PathToUtf8(projDir).c_str()));
    zre_destroy(ctx);

    ZREContext* ctx2 = zre_create();
    CHECK(zre_project_open(ctx2, zre::PathToUtf8(projDir).c_str()));
    {
        const char* ej = zre_entity_get_json(ctx2, cubeId);
        zre::JsonValue e;
        CHECK(zre::JsonValue::Parse(ej, e));
        zre_free_string(ej);
        CHECK(e.Get("name").AsString() == "TestBarrier");
        CHECK(std::abs(e.Get("transform").Get("position").AsArray()[0].AsFloat() - 4.0f) < 1e-4f);

        // Verify imported mesh reloaded
        ZREMeshView mv2{};
        CHECK(zre_mesh_get_render_data(ctx2, meshKey.c_str(), &mv2));
        CHECK(mv2.vertexCount == 3);
    }

    // Play Mode physics & state restoration test
    CHECK(zre_play_start(ctx2));
    CHECK(zre_play_is_playing(ctx2));
    zre_play_set_input(ctx2, 1.0f, 0.0f, 0.25f, false);
    for (int i = 0; i < 60; ++i) {
        zre_play_step(ctx2, 1.0f / 60.0f);
    }
    const char* telStr = zre_play_get_telemetry_json(ctx2);
    zre::JsonValue tel;
    CHECK(zre::JsonValue::Parse(telStr, tel));
    zre_free_string(telStr);
    CHECK(tel.Get("active").AsBool());
    CHECK(tel.Get("speedKmh").AsFloat() > 15.0f);

    CHECK(zre_play_stop(ctx2));
    CHECK(!zre_play_is_playing(ctx2));

    zre_destroy(ctx2);
    fs::remove_all(tempRoot, ec);
    return 0;
}

int main() {
    if (TestMathAndPicking() != 0) return 1;
    if (TestJsonRoundTrip() != 0) return 1;
    if (TestGltfLoader() != 0) return 1;
    if (TestProjectSceneUndoImportAndPlay() != 0) return 1;
    std::cout << "ALL ZRE CORE TESTS PASSED\n";
    return 0;
}
