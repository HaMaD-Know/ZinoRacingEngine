#ifndef ZRE_C_API_H
#define ZRE_C_API_H

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct ZREContext ZREContext;

typedef struct ZREVertex {
    float pos[3];
    float normal[3];
    float uv[2];
    float color[4];
} ZREVertex;

typedef struct ZREMeshView {
    const ZREVertex* vertices;
    uint32_t vertexCount;
    const uint32_t* indices;
    uint32_t indexCount;
    float boundsMin[3];
    float boundsMax[3];
} ZREMeshView;

// Lifecycle
ZREContext* zre_create(void);
void zre_destroy(ZREContext* ctx);
void zre_free_string(const char* str);
const char* zre_last_error(ZREContext* ctx);

// Project Management (.zreproj)
bool zre_project_create(ZREContext* ctx, const char* projectDir, const char* projectName, const char* templateName);
bool zre_project_open(ZREContext* ctx, const char* projectDir);
bool zre_project_save(ZREContext* ctx);
bool zre_project_autosave(ZREContext* ctx);
bool zre_project_has_recovery(ZREContext* ctx, const char* projectDir);
bool zre_project_recover(ZREContext* ctx);
void zre_project_discard_recovery(ZREContext* ctx);
bool zre_project_is_dirty(ZREContext* ctx);
bool zre_project_set_graphics_preset(ZREContext* ctx, const char* presetName);
const char* zre_project_get_info_json(ZREContext* ctx);

// Scene & Entities
const char* zre_scene_get_tree_json(ZREContext* ctx);
const char* zre_entity_get_json(ZREContext* ctx, uint64_t entityId);
uint64_t zre_entity_create_primitive(ZREContext* ctx, const char* kind, const char* name, uint64_t parentId);
uint64_t zre_entity_create_from_asset(ZREContext* ctx, const char* assetGuid, const char* name, uint64_t parentId);
bool zre_entity_delete(ZREContext* ctx, uint64_t entityId);
uint64_t zre_entity_duplicate(ZREContext* ctx, uint64_t entityId);
bool zre_entity_rename(ZREContext* ctx, uint64_t entityId, const char* newName);
bool zre_entity_set_flags(ZREContext* ctx, uint64_t entityId, bool visible, bool locked);
bool zre_entity_reparent(ZREContext* ctx, uint64_t entityId, uint64_t newParentId);

bool zre_entity_set_transform(ZREContext* ctx, uint64_t entityId,
                              float px, float py, float pz,
                              float rx, float ry, float rz,
                              float sx, float sy, float sz,
                              bool recordUndo);

bool zre_entity_set_material(ZREContext* ctx, uint64_t entityId,
                             float r, float g, float b, float a,
                             float metallic, float roughness, float clearcoat);

bool zre_entity_add_component(ZREContext* ctx, uint64_t entityId, const char* componentType);
bool zre_entity_remove_component(ZREContext* ctx, uint64_t entityId, const char* componentType);

bool zre_entity_set_vehicle(ZREContext* ctx, uint64_t entityId,
                            const char* preset, float massKg,
                            float maxEngineForce, float maxBrakeForce,
                            float maxSteerDeg, float tireGrip,
                            float dragCoeff, float wheelbase);

bool zre_entity_set_light(ZREContext* ctx, uint64_t entityId,
                          const char* lightType,
                          float r, float g, float b,
                          float intensity, float range, bool castShadows);

bool zre_entity_set_camera(ZREContext* ctx, uint64_t entityId,
                           float fovDeg, float nearClip, float farClip, bool isPlayCamera);

bool zre_entity_set_collider(ZREContext* ctx, uint64_t entityId,
                             const char* shape, float hx, float hy, float hz, bool isTrigger);

uint64_t zre_scene_pick_ray(ZREContext* ctx,
                            float ox, float oy, float oz,
                            float dx, float dy, float dz);

bool zre_entity_get_world_matrix(ZREContext* ctx, uint64_t entityId, float outMat16[16]);

// Undo / Redo
bool zre_can_undo(ZREContext* ctx);
bool zre_can_redo(ZREContext* ctx);
bool zre_undo(ZREContext* ctx);
bool zre_redo(ZREContext* ctx);
const char* zre_undo_label(ZREContext* ctx);
const char* zre_redo_label(ZREContext* ctx);

// Meshes & Render State
bool zre_mesh_get_render_data(ZREContext* ctx, const char* meshKey, ZREMeshView* outView);
const char* zre_render_list_get_json(ZREContext* ctx);

// Assets
const char* zre_asset_import_file(ZREContext* ctx,
                                  const char* sourceFilePath,
                                  const char* provider,
                                  const char* sourceUrl,
                                  const char* license,
                                  const char* attribution);
const char* zre_asset_list_json(ZREContext* ctx);

// Play Mode & Vehicle Simulation
bool zre_play_start(ZREContext* ctx);
bool zre_play_stop(ZREContext* ctx);
bool zre_play_is_playing(ZREContext* ctx);
void zre_play_set_paused(ZREContext* ctx, bool paused);
bool zre_play_is_paused(ZREContext* ctx);
void zre_play_step(ZREContext* ctx, float deltaSec);
void zre_play_set_input(ZREContext* ctx, float throttle, float brake, float steer, bool handbrake);
void zre_play_reset_vehicle(ZREContext* ctx);
const char* zre_play_get_telemetry_json(ZREContext* ctx);

// Logger
void zre_log_add(ZREContext* ctx, int level, const char* category, const char* message);
const char* zre_log_get_json(ZREContext* ctx);
void zre_log_clear(ZREContext* ctx);

#ifdef __cplusplus
}
#endif

#endif // ZRE_C_API_H
