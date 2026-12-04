#include "CAPI/zre_c_api.h"

#include "Core/Animation.hpp"
#include "Core/BlockVM.hpp"
#include "Core/CommandStack.hpp"
#include "Core/Exporter.hpp"
#include "Core/Json.hpp"
#include "Core/Logger.hpp"
#include "Core/Mesh.hpp"
#include "Core/Particles.hpp"
#include "Core/Project.hpp"
#include "Core/RaceManager.hpp"
#include "Core/Scene.hpp"
#include "Core/Track.hpp"
#include "Core/UIScreen.hpp"
#include "Core/Validator.hpp"
#include "Core/World.hpp"

#include <cstdlib>
#include <cstring>
#include <string>

struct ZREContext {
    zre::Logger logger;
    zre::MeshLibrary meshes;
    zre::Scene scene;
    zre::CommandStack commands;
    zre::ProjectManager project;
    zre::ProjectStudios studios;
    zre::BlockVM blockVM;
    zre::ParticleSystem particles;
    zre::RaceManager raceManager;
    std::string lastError;
};

static const char* AllocCString(const std::string& s) {
    char* ptr = static_cast<char*>(std::malloc(s.size() + 1));
    if (!ptr) return nullptr;
    std::memcpy(ptr, s.data(), s.size());
    ptr[s.size()] = '\0';
    return ptr;
}

static bool TransformEquals(const zre::TransformComponent& a, const zre::TransformComponent& b) {
    auto eq = [](float x, float y) { return std::abs(x - y) < 1e-5f; };
    return eq(a.position.x, b.position.x) && eq(a.position.y, b.position.y) && eq(a.position.z, b.position.z) &&
           eq(a.rotationDeg.x, b.rotationDeg.x) && eq(a.rotationDeg.y, b.rotationDeg.y) && eq(a.rotationDeg.z, b.rotationDeg.z) &&
           eq(a.scale.x, b.scale.x) && eq(a.scale.y, b.scale.y) && eq(a.scale.z, b.scale.z);
}

static void SyncTrackAndTerrainMeshes(ZREContext* ctx) {
    ctx->meshes.RegisterMesh("track:active", zre::TrackBuilder::GenerateTrackMesh(ctx->studios.track));
    if (ctx->studios.terrain.enabled) {
        ctx->meshes.RegisterMesh("world:terrain", zre::WorldBuilder::GenerateTerrainMesh(ctx->studios.terrain, ctx->studios.track));
    } else {
        ctx->meshes.RegisterMesh("world:terrain", zre::MeshData{});
    }
}

extern "C" {

ZREContext* zre_create(void) {
    auto* ctx = new ZREContext();
    ctx->logger.Info("Core", "ZRE C++20 Engine Core initialized (v0.3.0)");
    ctx->scene.LoadTemplate("Test Track");
    ctx->project.LoadOrInitStudios("Test Track", ctx->scene, ctx->studios, ctx->meshes, ctx->logger);
    ctx->blockVM.LoadGraph(ctx->studios.blockGraph);
    ctx->particles.SetConfig(ctx->studios.particleConfig);
    ctx->raceManager.SetConfig(ctx->studios.raceConfig);
    return ctx;
}

void zre_destroy(ZREContext* ctx) {
    delete ctx;
}

void zre_free_string(const char* str) {
    std::free(const_cast<char*>(str));
}

const char* zre_last_error(ZREContext* ctx) {
    if (!ctx) return AllocCString("Null context");
    return AllocCString(ctx->lastError);
}

bool zre_project_create(ZREContext* ctx, const char* projectDir, const char* projectName, const char* templateName) {
    if (!ctx || !projectDir) return false;
    ctx->commands.Clear();
    std::string tmpl = templateName ? templateName : "Test Track";
    std::string err;
    bool ok = ctx->project.CreateProject(
        projectDir,
        projectName ? projectName : "UntitledRacingGame",
        tmpl,
        ctx->scene, ctx->meshes, ctx->logger, err);
    if (!ok) {
        ctx->lastError = err;
        return false;
    }
    ctx->project.LoadOrInitStudios(tmpl, ctx->scene, ctx->studios, ctx->meshes, ctx->logger);
    ctx->blockVM.LoadGraph(ctx->studios.blockGraph);
    ctx->particles.SetConfig(ctx->studios.particleConfig);
    ctx->raceManager.SetConfig(ctx->studios.raceConfig);
    ctx->project.SaveStudios(ctx->studios, ctx->logger, err);
    return true;
}

bool zre_project_open(ZREContext* ctx, const char* projectDir) {
    if (!ctx || !projectDir) return false;
    ctx->commands.Clear();
    std::string err;
    bool ok = ctx->project.OpenProject(projectDir, ctx->scene, ctx->meshes, ctx->logger, err);
    if (!ok) {
        ctx->lastError = err;
        return false;
    }
    ctx->project.LoadOrInitStudios(ctx->project.GetInfo().templateName, ctx->scene, ctx->studios, ctx->meshes, ctx->logger);
    ctx->blockVM.LoadGraph(ctx->studios.blockGraph);
    ctx->particles.SetConfig(ctx->studios.particleConfig);
    ctx->raceManager.SetConfig(ctx->studios.raceConfig);
    return true;
}

bool zre_project_save(ZREContext* ctx) {
    if (!ctx) return false;
    std::string err;
    bool ok = ctx->project.SaveProject(ctx->scene, ctx->logger, err);
    if (ok) {
        ok = ctx->project.SaveStudios(ctx->studios, ctx->logger, err);
    }
    if (ok) ctx->commands.MarkClean();
    else ctx->lastError = err;
    return ok;
}

bool zre_project_autosave(ZREContext* ctx) {
    if (!ctx) return false;
    return ctx->project.WriteAutosaveRecovery(ctx->scene, ctx->logger);
}

bool zre_project_has_recovery(ZREContext* ctx, const char* projectDir) {
    if (!ctx || !projectDir) return false;
    return ctx->project.HasRecovery(projectDir);
}

bool zre_project_recover(ZREContext* ctx) {
    if (!ctx) return false;
    std::string err;
    bool ok = ctx->project.RecoverProject(ctx->scene, ctx->logger, err);
    if (ok) ctx->commands.MarkDirty();
    else ctx->lastError = err;
    return ok;
}

void zre_project_discard_recovery(ZREContext* ctx) {
    if (!ctx) return;
    ctx->project.DiscardRecovery();
}

bool zre_project_is_dirty(ZREContext* ctx) {
    if (!ctx) return false;
    return ctx->commands.IsDirty();
}

bool zre_project_set_graphics_preset(ZREContext* ctx, const char* presetName) {
    if (!ctx || !presetName) return false;
    ctx->project.SetGraphicsPreset(presetName);
    ctx->commands.MarkDirty();
    ctx->logger.Info("Renderer", std::string("Graphics preset switched to ") + presetName);
    return true;
}

const char* zre_project_get_info_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->project.GetInfoJson());
}

const char* zre_project_export_bundle_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{\"success\":false,\"error\":\"Null context\"}");
    auto rep = zre::ProjectExporter::ExportRuntimeBundle(
        ctx->project.GetInfo(),
        ctx->project.GetAssets(),
        ctx->scene,
        ctx->studios.track,
        ctx->studios.environment,
        ctx->studios.terrain,
        ctx->studios.raceConfig,
        ctx->studios.uiScreen,
        ctx->studios.blockGraph,
        ctx->studios.animationClip,
        ctx->studios.particleConfig,
        ctx->logger);
    return AllocCString(rep.ToJson());
}

const char* zre_project_validate_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{\"passed\":false}");
    auto rep = zre::ProjectValidator::Validate(
        ctx->project.GetInfo(),
        ctx->project.GetAssets(),
        ctx->scene,
        ctx->studios.track,
        ctx->studios.blockGraph);
    return AllocCString(rep.ToJson());
}

int zre_project_repair_references(ZREContext* ctx) {
    if (!ctx) return 0;
    int fixed = zre::ProjectValidator::RepairBrokenReferences(ctx->scene, ctx->logger);
    if (fixed > 0) ctx->commands.MarkDirty();
    return fixed;
}

bool zre_prefab_save(ZREContext* ctx, uint64_t entityId, const char* prefabName) {
    if (!ctx) return false;
    std::string err;
    bool ok = ctx->project.SavePrefab(entityId, prefabName ? prefabName : "", ctx->scene, ctx->logger, err);
    if (!ok) ctx->lastError = err;
    return ok;
}

const char* zre_prefab_list_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("[]");
    zre::JsonValue arr = zre::JsonValue::MakeArray();
    for (const auto& p : ctx->project.ListPrefabs()) arr.PushBack(p);
    return AllocCString(arr.Dump(0));
}

uint64_t zre_prefab_instantiate(ZREContext* ctx, const char* prefabName) {
    if (!ctx || !prefabName) return 0;
    uint64_t id = ctx->project.InstantiatePrefab(prefabName, ctx->scene, ctx->logger);
    if (id != 0) ctx->commands.MarkDirty();
    return id;
}

const char* zre_scene_get_tree_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("[]");
    return AllocCString(ctx->scene.GetTreeJson());
}

const char* zre_entity_get_json(ZREContext* ctx, uint64_t entityId) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->scene.GetEntityJson(entityId));
}

uint64_t zre_entity_create_primitive(ZREContext* ctx, const char* kind, const char* name, uint64_t parentId) {
    if (!ctx || !kind) return 0;
    std::string k = kind;
    zre::Entity e;
    e.id = ctx->scene.AllocateEntityId();
    e.parentId = parentId;

    if (k == "cube") {
        e.name = name && *name ? name : "Cube";
        e.meshRenderer = zre::MeshRendererComponent{"builtin:cube", ""};
        e.material = zre::MaterialComponent{};
        e.collider = zre::ColliderComponent{zre::ColliderShape::Box, {0.5f, 0.5f, 0.5f}, false};
        e.transform.position = {0.0f, 0.5f, 0.0f};
    } else if (k == "sphere") {
        e.name = name && *name ? name : "Sphere";
        e.meshRenderer = zre::MeshRendererComponent{"builtin:sphere", ""};
        e.material = zre::MaterialComponent{};
        e.collider = zre::ColliderComponent{zre::ColliderShape::Sphere, {0.5f, 0.5f, 0.5f}, false};
        e.transform.position = {0.0f, 0.5f, 0.0f};
    } else if (k == "plane") {
        e.name = name && *name ? name : "Plane";
        e.meshRenderer = zre::MeshRendererComponent{"builtin:plane", ""};
        e.material = zre::MaterialComponent{};
    } else if (k == "cylinder") {
        e.name = name && *name ? name : "Cylinder";
        e.meshRenderer = zre::MeshRendererComponent{"builtin:cylinder", ""};
        e.material = zre::MaterialComponent{};
        e.transform.position = {0.0f, 0.5f, 0.0f};
    } else if (k == "cone") {
        e.name = name && *name ? name : "Cone";
        e.meshRenderer = zre::MeshRendererComponent{"builtin:cone", ""};
        e.material = zre::MaterialComponent{{0.96f, 0.44f, 0.08f, 1.0f}, 0.05f, 0.4f, 0.0f, {0,0,0}, false};
        e.transform.position = {0.0f, 0.5f, 0.0f};
    } else if (k == "car") {
        e.name = name && *name ? name : "Race Car";
        e.meshRenderer = zre::MeshRendererComponent{"builtin:sample_car", ""};
        e.material = zre::MaterialComponent{{0.88f, 0.14f, 0.18f, 1.0f}, 0.42f, 0.22f, 0.85f, {0,0,0}, false};
        e.vehicle = zre::VehicleComponent{};
        e.collider = zre::ColliderComponent{zre::ColliderShape::Box, {0.98f, 0.65f, 2.2f}, false};
    } else if (k == "track_pad") {
        e.name = name && *name ? name : "Track Pad";
        e.meshRenderer = zre::MeshRendererComponent{"builtin:track_pad", ""};
        e.material = zre::MaterialComponent{{1, 1, 1, 1}, 0.05f, 0.78f, 0.0f, {0,0,0}, false};
    } else if (k == "dir_light") {
        e.name = name && *name ? name : "Directional Light";
        e.light = zre::LightComponent{zre::LightType::Directional, {1.0f, 0.96f, 0.90f}, 2.4f, 100.0f, true};
        e.transform.position = {0.0f, 10.0f, 0.0f};
        e.transform.rotationDeg = {-50.0f, 30.0f, 0.0f};
    } else if (k == "point_light") {
        e.name = name && *name ? name : "Point Light";
        e.light = zre::LightComponent{zre::LightType::Point, {1.0f, 0.88f, 0.72f}, 4.0f, 25.0f, false};
        e.transform.position = {0.0f, 4.0f, 0.0f};
    } else if (k == "camera") {
        e.name = name && *name ? name : "Camera";
        e.camera = zre::CameraComponent{};
        e.transform.position = {0.0f, 3.0f, -6.0f};
    } else {
        e.name = name && *name ? name : "Empty Group";
    }

    uint64_t newId = e.id;
    zre::EditorCommand cmd;
    cmd.label = "Create " + e.name;
    cmd.redoFn = [e](zre::Scene& s) { s.InsertEntityExact(e); };
    cmd.undoFn = [newId](zre::Scene& s) { s.RemoveEntityRecursive(newId); };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    ctx->logger.Info("Scene", "Created entity '" + e.name + "' (id=" + std::to_string(newId) + ")");
    return newId;
}

uint64_t zre_entity_create_from_asset(ZREContext* ctx, const char* assetGuid, const char* name, uint64_t parentId) {
    if (!ctx || !assetGuid) return 0;
    std::string guid = assetGuid;
    std::string meshKey = "asset:" + guid;
    if (!ctx->meshes.HasMesh(meshKey)) {
        ctx->lastError = "Mesh not loaded for asset GUID: " + guid;
        return 0;
    }

    zre::Entity e;
    e.id = ctx->scene.AllocateEntityId();
    e.parentId = parentId;
    e.name = (name && *name) ? name : "Imported Mesh";
    e.meshRenderer = zre::MeshRendererComponent{meshKey, guid};
    e.material = zre::MaterialComponent{{1.0f, 1.0f, 1.0f, 1.0f}, 0.15f, 0.45f, 0.0f, {0,0,0}, false};

    uint64_t newId = e.id;
    zre::EditorCommand cmd;
    cmd.label = "Place " + e.name;
    cmd.redoFn = [e](zre::Scene& s) { s.InsertEntityExact(e); };
    cmd.undoFn = [newId](zre::Scene& s) { s.RemoveEntityRecursive(newId); };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    ctx->logger.Info("Scene", "Placed asset '" + e.name + "' into scene");
    return newId;
}

bool zre_entity_delete(ZREContext* ctx, uint64_t entityId) {
    if (!ctx || !ctx->scene.FindEntity(entityId)) return false;
    zre::JsonValue snapshot = ctx->scene.ToJson();
    std::string entName = ctx->scene.FindEntity(entityId)->name;

    zre::EditorCommand cmd;
    cmd.label = "Delete " + entName;
    cmd.redoFn = [entityId](zre::Scene& s) { s.RemoveEntityRecursive(entityId); };
    cmd.undoFn = [snapshot](zre::Scene& s) { s.FromJson(snapshot); };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    ctx->logger.Info("Scene", "Deleted entity '" + entName + "'");
    return true;
}

uint64_t zre_entity_duplicate(ZREContext* ctx, uint64_t entityId) {
    if (!ctx) return 0;
    const zre::Entity* src = ctx->scene.FindEntity(entityId);
    if (!src) return 0;

    zre::Entity copy = *src;
    copy.id = ctx->scene.AllocateEntityId();
    copy.name = src->name + " Copy";
    copy.transform.position.x += 1.5f;
    uint64_t newId = copy.id;

    zre::EditorCommand cmd;
    cmd.label = "Duplicate " + src->name;
    cmd.redoFn = [copy](zre::Scene& s) { s.InsertEntityExact(copy); };
    cmd.undoFn = [newId](zre::Scene& s) { s.RemoveEntityRecursive(newId); };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return newId;
}

bool zre_entity_rename(ZREContext* ctx, uint64_t entityId, const char* newName) {
    if (!ctx || !newName) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e) return false;
    std::string oldName = e->name;
    std::string targetName = newName;
    if (oldName == targetName) return true;

    zre::EditorCommand cmd;
    cmd.label = "Rename " + oldName;
    cmd.redoFn = [entityId, targetName](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->name = targetName;
    };
    cmd.undoFn = [entityId, oldName](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->name = oldName;
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

bool zre_entity_set_flags(ZREContext* ctx, uint64_t entityId, bool visible, bool locked) {
    if (!ctx) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e) return false;
    bool oldVis = e->visible;
    bool oldLock = e->locked;
    if (oldVis == visible && oldLock == locked) return true;

    zre::EditorCommand cmd;
    cmd.label = "Set Flags";
    cmd.redoFn = [entityId, visible, locked](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) {
            ent->visible = visible;
            ent->locked = locked;
        }
    };
    cmd.undoFn = [entityId, oldVis, oldLock](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) {
            ent->visible = oldVis;
            ent->locked = oldLock;
        }
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

bool zre_entity_reparent(ZREContext* ctx, uint64_t entityId, uint64_t newParentId) {
    if (!ctx) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e) return false;
    uint64_t oldParent = e->parentId;
    if (oldParent == newParentId) return true;
    if (!ctx->scene.ReparentEntity(entityId, newParentId)) return false;

    zre::EditorCommand cmd;
    cmd.label = "Reparent " + e->name;
    cmd.redoFn = [entityId, newParentId](zre::Scene& s) { s.ReparentEntity(entityId, newParentId); };
    cmd.undoFn = [entityId, oldParent](zre::Scene& s) { s.ReparentEntity(entityId, oldParent); };
    ctx->commands.RecordExecuted(std::move(cmd));
    return true;
}

bool zre_entity_set_transform(ZREContext* ctx, uint64_t entityId,
                              float px, float py, float pz,
                              float rx, float ry, float rz,
                              float sx, float sy, float sz,
                              bool recordUndo) {
    if (!ctx) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e) return false;

    zre::TransformComponent oldTr = e->transform;
    zre::TransformComponent newTr;
    newTr.position = {px, py, pz};
    newTr.rotationDeg = {rx, ry, rz};
    newTr.scale = {sx, sy, sz};

    if (!recordUndo) {
        e->transform = newTr;
        ctx->commands.MarkDirty();
        return true;
    }

    if (TransformEquals(oldTr, newTr)) return true;

    zre::EditorCommand cmd;
    cmd.label = "Transform " + e->name;
    cmd.redoFn = [entityId, newTr](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->transform = newTr;
    };
    cmd.undoFn = [entityId, oldTr](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->transform = oldTr;
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

bool zre_entity_set_material(ZREContext* ctx, uint64_t entityId,
                             float r, float g, float b, float a,
                             float metallic, float roughness, float clearcoat) {
    if (!ctx) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e || !e->material.has_value()) return false;

    zre::MaterialComponent oldMat = *e->material;
    zre::MaterialComponent newMat = oldMat;
    newMat.baseColor[0] = r; newMat.baseColor[1] = g; newMat.baseColor[2] = b; newMat.baseColor[3] = a;
    newMat.metallic = metallic;
    newMat.roughness = roughness;
    newMat.clearcoat = clearcoat;

    zre::EditorCommand cmd;
    cmd.label = "Edit Material";
    cmd.redoFn = [entityId, newMat](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->material = newMat;
    };
    cmd.undoFn = [entityId, oldMat](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->material = oldMat;
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

bool zre_entity_add_component(ZREContext* ctx, uint64_t entityId, const char* componentType) {
    if (!ctx || !componentType) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e) return false;
    std::string ct = componentType;
    zre::Entity prev = *e;
    zre::Entity next = *e;

    if (ct == "material") {
        if (next.material) return true;
        next.material = zre::MaterialComponent{};
    } else if (ct == "light") {
        if (next.light) return true;
        next.light = zre::LightComponent{};
    } else if (ct == "camera") {
        if (next.camera) return true;
        next.camera = zre::CameraComponent{};
    } else if (ct == "collider") {
        if (next.collider) return true;
        next.collider = zre::ColliderComponent{};
    } else if (ct == "vehicle") {
        if (next.vehicle) return true;
        next.vehicle = zre::VehicleComponent{};
    } else if (ct == "meshRenderer") {
        if (next.meshRenderer) return true;
        next.meshRenderer = zre::MeshRendererComponent{"builtin:cube", ""};
    } else {
        return false;
    }

    zre::EditorCommand cmd;
    cmd.label = "Add " + ct;
    cmd.redoFn = [entityId, next](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) *ent = next;
    };
    cmd.undoFn = [entityId, prev](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) *ent = prev;
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

bool zre_entity_remove_component(ZREContext* ctx, uint64_t entityId, const char* componentType) {
    if (!ctx || !componentType) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e) return false;
    std::string ct = componentType;
    zre::Entity prev = *e;
    zre::Entity next = *e;

    if (ct == "material") next.material.reset();
    else if (ct == "light") next.light.reset();
    else if (ct == "camera") next.camera.reset();
    else if (ct == "collider") next.collider.reset();
    else if (ct == "vehicle") next.vehicle.reset();
    else if (ct == "meshRenderer") next.meshRenderer.reset();
    else return false;

    zre::EditorCommand cmd;
    cmd.label = "Remove " + ct;
    cmd.redoFn = [entityId, next](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) *ent = next;
    };
    cmd.undoFn = [entityId, prev](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) *ent = prev;
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

bool zre_entity_set_vehicle(ZREContext* ctx, uint64_t entityId,
                            const char* preset, float massKg,
                            float maxEngineForce, float maxBrakeForce,
                            float maxSteerDeg, float tireGrip,
                            float dragCoeff, float wheelbase) {
    if (!ctx) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e || !e->vehicle.has_value()) return false;

    zre::VehicleComponent oldV = *e->vehicle;
    zre::VehicleComponent newV;
    newV.preset = preset ? preset : "Balanced";
    newV.massKg = massKg;
    newV.maxEngineForce = maxEngineForce;
    newV.maxBrakeForce = maxBrakeForce;
    newV.maxSteerDeg = maxSteerDeg;
    newV.tireGrip = tireGrip;
    newV.dragCoeff = dragCoeff;
    newV.wheelbase = wheelbase;

    zre::EditorCommand cmd;
    cmd.label = "Tune Vehicle";
    cmd.redoFn = [entityId, newV](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->vehicle = newV;
    };
    cmd.undoFn = [entityId, oldV](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->vehicle = oldV;
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

bool zre_entity_set_light(ZREContext* ctx, uint64_t entityId,
                          const char* lightType,
                          float r, float g, float b,
                          float intensity, float range, bool castShadows) {
    if (!ctx) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e || !e->light.has_value()) return false;

    zre::LightComponent oldL = *e->light;
    zre::LightComponent newL;
    std::string lt = lightType ? lightType : "directional";
    if (lt == "point") newL.type = zre::LightType::Point;
    else if (lt == "spot") newL.type = zre::LightType::Spot;
    else newL.type = zre::LightType::Directional;
    newL.color[0] = r; newL.color[1] = g; newL.color[2] = b;
    newL.intensity = intensity;
    newL.range = range;
    newL.castShadows = castShadows;

    zre::EditorCommand cmd;
    cmd.label = "Edit Light";
    cmd.redoFn = [entityId, newL](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->light = newL;
    };
    cmd.undoFn = [entityId, oldL](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->light = oldL;
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

bool zre_entity_set_camera(ZREContext* ctx, uint64_t entityId,
                           float fovDeg, float nearClip, float farClip, bool isPlayCamera) {
    if (!ctx) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e || !e->camera.has_value()) return false;

    zre::CameraComponent oldC = *e->camera;
    zre::CameraComponent newC{fovDeg, nearClip, farClip, isPlayCamera};

    zre::EditorCommand cmd;
    cmd.label = "Edit Camera";
    cmd.redoFn = [entityId, newC](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->camera = newC;
    };
    cmd.undoFn = [entityId, oldC](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->camera = oldC;
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

bool zre_entity_set_collider(ZREContext* ctx, uint64_t entityId,
                             const char* shape, float hx, float hy, float hz, bool isTrigger) {
    if (!ctx) return false;
    zre::Entity* e = ctx->scene.FindEntity(entityId);
    if (!e || !e->collider.has_value()) return false;

    zre::ColliderComponent oldC = *e->collider;
    zre::ColliderComponent newC;
    std::string sh = shape ? shape : "box";
    if (sh == "sphere") newC.shape = zre::ColliderShape::Sphere;
    else if (sh == "mesh") newC.shape = zre::ColliderShape::Mesh;
    else newC.shape = zre::ColliderShape::Box;
    newC.halfExtents = {hx, hy, hz};
    newC.isTrigger = isTrigger;

    zre::EditorCommand cmd;
    cmd.label = "Edit Collider";
    cmd.redoFn = [entityId, newC](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->collider = newC;
    };
    cmd.undoFn = [entityId, oldC](zre::Scene& s) {
        if (auto* ent = s.FindEntity(entityId)) ent->collider = oldC;
    };
    ctx->commands.Execute(ctx->scene, std::move(cmd));
    return true;
}

uint64_t zre_scene_pick_ray(ZREContext* ctx,
                            float ox, float oy, float oz,
                            float dx, float dy, float dz) {
    if (!ctx) return 0;
    zre::Ray r{{ox, oy, oz}, zre::Normalize({dx, dy, dz})};
    return ctx->scene.PickEntity(r, ctx->meshes);
}

bool zre_entity_get_world_matrix(ZREContext* ctx, uint64_t entityId, float outMat16[16]) {
    if (!ctx || !outMat16 || !ctx->scene.FindEntity(entityId)) return false;
    zre::Mat4 m = ctx->scene.GetWorldMatrix(entityId);
    std::memcpy(outMat16, m.m, sizeof(float) * 16);
    return true;
}

bool zre_can_undo(ZREContext* ctx) { return ctx ? ctx->commands.CanUndo() : false; }
bool zre_can_redo(ZREContext* ctx) { return ctx ? ctx->commands.CanRedo() : false; }
bool zre_undo(ZREContext* ctx) { return ctx ? ctx->commands.Undo(ctx->scene) : false; }
bool zre_redo(ZREContext* ctx) { return ctx ? ctx->commands.Redo(ctx->scene) : false; }
const char* zre_undo_label(ZREContext* ctx) { return AllocCString(ctx ? ctx->commands.GetUndoLabel() : ""); }
const char* zre_redo_label(ZREContext* ctx) { return AllocCString(ctx ? ctx->commands.GetRedoLabel() : ""); }

bool zre_mesh_get_render_data(ZREContext* ctx, const char* meshKey, ZREMeshView* outView) {
    if (!ctx || !meshKey || !outView) return false;
    const zre::MeshData* m = ctx->meshes.FindMesh(meshKey);
    if (!m || m->vertices.empty() || m->indices.empty()) return false;
    static_assert(sizeof(ZREVertex) == sizeof(zre::Vertex), "Vertex ABI size mismatch");
    outView->vertices = reinterpret_cast<const ZREVertex*>(m->vertices.data());
    outView->vertexCount = static_cast<uint32_t>(m->vertices.size());
    outView->indices = m->indices.data();
    outView->indexCount = static_cast<uint32_t>(m->indices.size());
    outView->boundsMin[0] = m->bounds.min.x;
    outView->boundsMin[1] = m->bounds.min.y;
    outView->boundsMin[2] = m->bounds.min.z;
    outView->boundsMax[0] = m->bounds.max.x;
    outView->boundsMax[1] = m->bounds.max.y;
    outView->boundsMax[2] = m->bounds.max.z;
    return true;
}

bool zre_mesh_get_embedded_texture(ZREContext* ctx, const char* meshKey, const uint8_t** outBytes, uint32_t* outSize) {
    if (!ctx || !meshKey || !outBytes || !outSize) return false;
    const zre::MeshData* m = ctx->meshes.FindMesh(meshKey);
    if (!m || m->embeddedBaseColorImage.empty()) return false;
    *outBytes = m->embeddedBaseColorImage.data();
    *outSize = static_cast<uint32_t>(m->embeddedBaseColorImage.size());
    return true;
}

const char* zre_render_list_get_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{\"items\":[],\"lights\":[]}");
    return AllocCString(ctx->scene.GetRenderListJson(ctx->meshes));
}

const char* zre_asset_import_file(ZREContext* ctx,
                                  const char* sourceFilePath,
                                  const char* provider,
                                  const char* sourceUrl,
                                  const char* license,
                                  const char* attribution) {
    zre::JsonValue res = zre::JsonValue::MakeObject();
    if (!ctx || !sourceFilePath) {
        res["success"] = false;
        res["error"] = "Invalid arguments";
        return AllocCString(res.Dump(0));
    }

    zre::AssetRecord rec;
    std::string warnings, err;
    bool ok = ctx->project.ImportGltfAsset(
        sourceFilePath,
        provider ? provider : "My Files",
        sourceUrl ? sourceUrl : "",
        license ? license : "User Owned",
        attribution ? attribution : "",
        ctx->meshes, ctx->logger, rec, warnings, err);

    res["success"] = ok;
    if (ok) {
        res["guid"] = rec.guid;
        res["name"] = rec.name;
        res["relativeThumbnailPath"] = rec.relativeThumbnailPath;
        res["vertexCount"] = rec.vertexCount;
        res["triangleCount"] = rec.triangleCount;
        res["warnings"] = warnings;
    } else {
        res["error"] = err;
        ctx->lastError = err;
    }
    return AllocCString(res.Dump(0));
}

const char* zre_asset_list_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("[]");
    return AllocCString(ctx->project.GetAssetsJson());
}

// MARK: - Track Studio

const char* zre_track_get_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->studios.track.ToJson().Dump(0));
}

bool zre_track_set_json(ZREContext* ctx, const char* jsonText) {
    if (!ctx || !jsonText) return false;
    zre::JsonValue j;
    if (!zre::JsonValue::Parse(jsonText, j)) return false;
    if (!ctx->studios.track.FromJson(j)) return false;
    SyncTrackAndTerrainMeshes(ctx);
    ctx->commands.MarkDirty();
    ctx->logger.Info("Track", "Updated track spline & regenerated mesh");
    return true;
}

bool zre_track_load_preset(ZREContext* ctx, const char* presetName) {
    if (!ctx || !presetName) return false;
    ctx->studios.track = zre::TrackDefinition::FromPreset(presetName);
    SyncTrackAndTerrainMeshes(ctx);
    ctx->commands.MarkDirty();
    ctx->logger.Info("Track", std::string("Loaded track preset '") + presetName + "'");
    return true;
}

const char* zre_track_validate_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{\"valid\":false}");
    return AllocCString(zre::TrackBuilder::Validate(ctx->studios.track).ToJson());
}

const char* zre_track_get_debug_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    auto samples = zre::TrackBuilder::SampleTrack(ctx->studios.track, 10);
    auto gates = zre::TrackBuilder::BuildCheckpoints(ctx->studios.track, samples);
    zre::JsonValue root = zre::JsonValue::MakeObject();

    zre::JsonValue line = zre::JsonValue::MakeArray();
    for (const auto& s : samples) {
        zre::JsonValue pt = zre::JsonValue::MakeArray();
        pt.PushBack(s.position.x);
        pt.PushBack(s.position.y + 0.12f);
        pt.PushBack(s.position.z);
        line.PushBack(std::move(pt));
    }
    root["racingLine"] = std::move(line);
    root["closedLoop"] = ctx->studios.track.closedLoop;

    zre::JsonValue cps = zre::JsonValue::MakeArray();
    for (const auto& g : gates) {
        zre::JsonValue gj = zre::JsonValue::MakeObject();
        gj["index"] = g.index;
        gj["x"] = g.center.x;
        gj["y"] = g.center.y;
        gj["z"] = g.center.z;
        gj["width"] = g.width;
        cps.PushBack(std::move(gj));
    }
    root["checkpoints"] = std::move(cps);
    return AllocCString(root.Dump(0));
}

// MARK: - World / Environment Studio

const char* zre_world_get_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    zre::JsonValue j = zre::JsonValue::MakeObject();
    j["environment"] = ctx->studios.environment.ToJson();
    j["terrain"] = ctx->studios.terrain.ToJson();
    return AllocCString(j.Dump(0));
}

bool zre_world_set_json(ZREContext* ctx, const char* jsonText) {
    if (!ctx || !jsonText) return false;
    zre::JsonValue j;
    if (!zre::JsonValue::Parse(jsonText, j)) return false;
    if (j.Has("environment")) ctx->studios.environment.FromJson(j.Get("environment"));
    if (j.Has("terrain")) ctx->studios.terrain.FromJson(j.Get("terrain"));
    SyncTrackAndTerrainMeshes(ctx);
    ctx->commands.MarkDirty();
    return true;
}

bool zre_world_apply_weather(ZREContext* ctx, const char* weatherPreset) {
    if (!ctx || !weatherPreset) return false;
    ctx->studios.environment.ApplyWeatherPreset(weatherPreset);
    ctx->commands.MarkDirty();
    ctx->logger.Info("World", std::string("Applied weather preset: ") + weatherPreset);
    return true;
}

bool zre_world_regenerate_terrain(ZREContext* ctx) {
    if (!ctx) return false;
    SyncTrackAndTerrainMeshes(ctx);
    ctx->logger.Info("World", "Regenerated procedural terrain (seed=" + std::to_string(ctx->studios.terrain.seed) + ")");
    return true;
}

// MARK: - Race Manager, Play Mode & Replay

const char* zre_race_get_config_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->studios.raceConfig.ToJson().Dump(0));
}

bool zre_race_set_config_json(ZREContext* ctx, const char* jsonText) {
    if (!ctx || !jsonText) return false;
    zre::JsonValue j;
    if (!zre::JsonValue::Parse(jsonText, j)) return false;
    if (!ctx->studios.raceConfig.FromJson(j)) return false;
    ctx->raceManager.SetConfig(ctx->studios.raceConfig);
    ctx->commands.MarkDirty();
    return true;
}

bool zre_play_start(ZREContext* ctx) {
    if (!ctx) return false;
    ctx->raceManager.SetConfig(ctx->studios.raceConfig);
    ctx->blockVM.LoadGraph(ctx->studios.blockGraph);
    return ctx->raceManager.StartSession(
        ctx->scene, ctx->studios.track, ctx->studios.terrain,
        ctx->studios.environment, ctx->blockVM, ctx->particles, ctx->logger);
}

bool zre_play_stop(ZREContext* ctx) {
    if (!ctx) return false;
    return ctx->raceManager.StopSession(ctx->scene, ctx->particles, ctx->logger);
}

bool zre_play_is_playing(ZREContext* ctx) {
    return ctx ? ctx->raceManager.IsPlaying() : false;
}

void zre_play_set_paused(ZREContext* ctx, bool paused) {
    if (ctx) ctx->raceManager.SetPaused(paused);
}

bool zre_play_is_paused(ZREContext* ctx) {
    return ctx ? ctx->raceManager.IsPaused() : false;
}

void zre_play_step(ZREContext* ctx, float deltaSec) {
    if (!ctx) return;
    ctx->raceManager.Step(
        ctx->scene, ctx->studios.track, ctx->studios.terrain,
        ctx->studios.environment, ctx->blockVM, ctx->particles, deltaSec);
}

void zre_play_set_input(ZREContext* ctx, float throttle, float brake, float steer, bool handbrake) {
    if (ctx) ctx->raceManager.SetPlayerInput({throttle, brake, steer, handbrake});
}

void zre_play_reset_vehicle(ZREContext* ctx) {
    if (ctx) ctx->raceManager.ResetPlayerVehicle(ctx->scene);
}

const char* zre_play_get_telemetry_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->raceManager.GetTelemetryAndStandingsJson(true));
}

bool zre_replay_start(ZREContext* ctx) {
    return ctx ? ctx->raceManager.StartReplay() : false;
}

void zre_replay_stop(ZREContext* ctx) {
    if (ctx) ctx->raceManager.StopReplay();
}

void zre_replay_set_speed(ZREContext* ctx, float speed) {
    if (ctx) ctx->raceManager.SetReplaySpeed(speed);
}

void zre_replay_scrub(ZREContext* ctx, float timeSec) {
    if (ctx) ctx->raceManager.ScrubReplay(timeSec, ctx->scene);
}

const char* zre_replay_get_info_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->raceManager.GetReplayInfoJson());
}

// MARK: - Animation & Particles/VFX

const char* zre_anim_get_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->studios.animationClip.ToJson().Dump(0));
}

bool zre_anim_set_json(ZREContext* ctx, const char* jsonText) {
    if (!ctx || !jsonText) return false;
    zre::JsonValue j;
    if (!zre::JsonValue::Parse(jsonText, j)) return false;
    if (!ctx->studios.animationClip.FromJson(j)) return false;
    ctx->commands.MarkDirty();
    return true;
}

void zre_anim_scrub(ZREContext* ctx, float timeSec) {
    if (!ctx) return;
    zre::AnimationSystem::EvaluateClip(ctx->studios.animationClip, timeSec, ctx->scene);
}

bool zre_anim_add_keyframe(ZREContext* ctx, uint64_t entityId, float timeSec, const char* easing) {
    if (!ctx) return false;
    const zre::Entity* ent = ctx->scene.FindEntity(entityId);
    if (!ent) return false;
    zre::EasingType e = zre::EasingType::EaseInOut;
    if (easing && std::string(easing) == "linear") e = zre::EasingType::Linear;
    else if (easing && std::string(easing) == "step") e = zre::EasingType::Step;
    zre::AnimationSystem::AddOrUpdateKeyframe(
        ctx->studios.animationClip, entityId, ent->name, timeSec, ent->transform, e);
    ctx->commands.MarkDirty();
    ctx->logger.Info("Animation", "Added keyframe for '" + ent->name + "'");
    return true;
}

const char* zre_particles_get_config_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->studios.particleConfig.ToJson().Dump(0));
}

bool zre_particles_set_config_json(ZREContext* ctx, const char* jsonText) {
    if (!ctx || !jsonText) return false;
    zre::JsonValue j;
    if (!zre::JsonValue::Parse(jsonText, j)) return false;
    if (!ctx->studios.particleConfig.FromJson(j)) return false;
    ctx->particles.SetConfig(ctx->studios.particleConfig);
    ctx->commands.MarkDirty();
    return true;
}

bool zre_particles_load_preset(ZREContext* ctx, const char* presetName) {
    if (!ctx || !presetName) return false;
    ctx->studios.particleConfig = zre::ParticleEmitterConfig::FromPreset(presetName);
    ctx->particles.SetConfig(ctx->studios.particleConfig);
    ctx->commands.MarkDirty();
    return true;
}

void zre_particles_burst_preview(ZREContext* ctx, float x, float y, float z, int count) {
    if (!ctx) return;
    ctx->particles.EmitBurst({x, y, z}, {0, 1.5f, 0}, count, ctx->studios.particleConfig);
}

void zre_particles_step(ZREContext* ctx, float deltaSec) {
    if (!ctx) return;
    ctx->particles.Step(deltaSec);
}

bool zre_particles_get_render_data(ZREContext* ctx, const ZREParticleInstance** outPtr, uint32_t* outCount) {
    if (!ctx || !outPtr || !outCount) return false;
    const auto& list = ctx->particles.GetRenderInstances();
    static_assert(sizeof(ZREParticleInstance) == sizeof(zre::ParticleInstance), "Particle ABI mismatch");
    *outPtr = list.empty() ? nullptr : reinterpret_cast<const ZREParticleInstance*>(list.data());
    *outCount = static_cast<uint32_t>(list.size());
    return true;
}

// MARK: - UI Maker

const char* zre_ui_get_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->studios.uiScreen.ToJson().Dump(0));
}

bool zre_ui_set_json(ZREContext* ctx, const char* jsonText) {
    if (!ctx || !jsonText) return false;
    zre::JsonValue j;
    if (!zre::JsonValue::Parse(jsonText, j)) return false;
    if (!ctx->studios.uiScreen.FromJson(j)) return false;
    ctx->commands.MarkDirty();
    return true;
}

bool zre_ui_load_template(ZREContext* ctx, const char* templateName) {
    if (!ctx || !templateName) return false;
    ctx->studios.uiScreen = zre::UIScreen::FromTemplate(templateName);
    ctx->commands.MarkDirty();
    ctx->logger.Info("UI", std::string("Loaded HUD template '") + templateName + "'");
    return true;
}

// MARK: - ZRE Blocks

const char* zre_blocks_get_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{}");
    return AllocCString(ctx->studios.blockGraph.ToJson().Dump(0));
}

bool zre_blocks_set_json(ZREContext* ctx, const char* jsonText) {
    if (!ctx || !jsonText) return false;
    zre::JsonValue j;
    if (!zre::JsonValue::Parse(jsonText, j)) return false;
    if (!ctx->studios.blockGraph.FromJson(j)) return false;
    ctx->blockVM.LoadGraph(ctx->studios.blockGraph);
    ctx->commands.MarkDirty();
    return true;
}

bool zre_blocks_load_recipe(ZREContext* ctx, const char* recipeName) {
    if (!ctx || !recipeName) return false;
    ctx->studios.blockGraph = zre::BlockGraph::FromRecipe(recipeName);
    ctx->blockVM.LoadGraph(ctx->studios.blockGraph);
    ctx->commands.MarkDirty();
    ctx->logger.Info("Blocks", std::string("Loaded block recipe '") + recipeName + "'");
    return true;
}

const char* zre_blocks_validate_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{\"valid\":false}");
    return AllocCString(ctx->studios.blockGraph.Validate().ToJson());
}

const char* zre_blocks_pseudocode(ZREContext* ctx) {
    if (!ctx) return AllocCString("");
    return AllocCString(ctx->studios.blockGraph.GeneratePseudocode());
}

const char* zre_blocks_execute_event(ZREContext* ctx, const char* eventKind, float speedKmh) {
    if (!ctx || !eventKind) return AllocCString("{}");
    auto fx = ctx->blockVM.ExecuteEvent(eventKind, {speedKmh, 1, 1, 1});
    zre::JsonValue j = zre::JsonValue::MakeObject();
    j["haltedByLoopGuard"] = fx.haltedByLoopGuard;
    j["speedBoostFactor"] = fx.speedBoostFactor;
    zre::JsonValue cues = zre::JsonValue::MakeArray();
    for (const auto& c : fx.audioCues) cues.PushBack(c);
    j["audioCues"] = std::move(cues);
    zre::JsonValue toasts = zre::JsonValue::MakeArray();
    for (const auto& t : fx.toasts) toasts.PushBack(t);
    j["toasts"] = std::move(toasts);
    return AllocCString(j.Dump(0));
}

const char* zre_blocks_get_trace_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("{\"variables\":{},\"trace\":[]}");
    return AllocCString(ctx->blockVM.TraceJson());
}

// MARK: - Logger

void zre_log_add(ZREContext* ctx, int level, const char* category, const char* message) {
    if (!ctx) return;
    zre::LogLevel lv = zre::LogLevel::Info;
    if (level == 0) lv = zre::LogLevel::Debug;
    else if (level == 2) lv = zre::LogLevel::Warning;
    else if (level >= 3) lv = zre::LogLevel::Error;
    ctx->logger.Log(lv, category ? category : "App", message ? message : "");
}

const char* zre_log_get_json(ZREContext* ctx) {
    if (!ctx) return AllocCString("[]");
    return AllocCString(ctx->logger.ToJson());
}

void zre_log_clear(ZREContext* ctx) {
    if (ctx) ctx->logger.Clear();
}

} // extern "C"
