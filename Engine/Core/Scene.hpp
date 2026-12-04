#pragma once

#include "Core/Json.hpp"
#include "Core/Math.hpp"
#include "Core/Mesh.hpp"

#include <cstdint>
#include <optional>
#include <string>
#include <vector>

namespace zre {

struct TransformComponent {
    Vec3 position{0.0f, 0.0f, 0.0f};
    Vec3 rotationDeg{0.0f, 0.0f, 0.0f};
    Vec3 scale{1.0f, 1.0f, 1.0f};
};

struct MeshRendererComponent {
    std::string meshKey = "builtin:cube";
    std::string assetGuid;
};

struct MaterialComponent {
    float baseColor[4] = {0.82f, 0.84f, 0.88f, 1.0f};
    float metallic = 0.15f;
    float roughness = 0.45f;
    float clearcoat = 0.0f;
    float emissive[3] = {0.0f, 0.0f, 0.0f};
    bool doubleSided = false;
};

enum class LightType { Directional = 0, Point = 1, Spot = 2 };

struct LightComponent {
    LightType type = LightType::Directional;
    float color[3] = {1.0f, 0.97f, 0.92f};
    float intensity = 2.4f;
    float range = 30.0f;
    bool castShadows = true;
};

struct CameraComponent {
    float fovDeg = 60.0f;
    float nearClip = 0.1f;
    float farClip = 1000.0f;
    bool isPlayCamera = true;
};

enum class ColliderShape { Box = 0, Sphere = 1, Mesh = 2 };

struct ColliderComponent {
    ColliderShape shape = ColliderShape::Box;
    Vec3 halfExtents{0.5f, 0.5f, 0.5f};
    bool isTrigger = false;
};

struct VehicleComponent {
    std::string preset = "Balanced";
    float massKg = 1350.0f;
    float maxEngineForce = 9500.0f;
    float maxBrakeForce = 12000.0f;
    float maxSteerDeg = 32.0f;
    float tireGrip = 1.05f;
    float dragCoeff = 0.32f;
    float wheelbase = 2.72f;
};

struct Entity {
    uint64_t id = 0;
    std::string name = "Entity";
    std::string tag = "Untagged";
    uint64_t parentId = 0;
    bool visible = true;
    bool locked = false;

    TransformComponent transform;
    std::optional<MeshRendererComponent> meshRenderer;
    std::optional<MaterialComponent> material;
    std::optional<LightComponent> light;
    std::optional<CameraComponent> camera;
    std::optional<ColliderComponent> collider;
    std::optional<VehicleComponent> vehicle;
};

class Scene {
public:
    std::string name = "MainScene";
    std::string templateName = "Test Track";

    void Clear();
    void LoadTemplate(const std::string& tmplName);

    uint64_t AllocateEntityId();
    Entity& CreateEntity(const std::string& entityName, uint64_t parentId = 0);
    bool InsertEntityExact(const Entity& entity);
    bool RemoveEntityRecursive(uint64_t id);

    Entity* FindEntity(uint64_t id);
    const Entity* FindEntity(uint64_t id) const;
    const std::vector<Entity>& GetEntities() const { return entities_; }
    std::vector<Entity>& GetEntitiesMut() { return entities_; }

    bool ReparentEntity(uint64_t id, uint64_t newParentId);
    bool IsDescendant(uint64_t potentialChildId, uint64_t potentialAncestorId) const;
    Mat4 GetWorldMatrix(uint64_t id) const;
    bool IsEffectivelyVisible(uint64_t id) const;

    uint64_t DuplicateEntity(uint64_t id);
    uint64_t PickEntity(const Ray& ray, const MeshLibrary& meshes) const;

    JsonValue ToJson() const;
    bool FromJson(const JsonValue& json);

    std::string GetTreeJson() const;
    std::string GetEntityJson(uint64_t id) const;
    std::string GetRenderListJson(const MeshLibrary& meshes) const;

private:
    std::vector<Entity> entities_;
    uint64_t nextEntityId_ = 1;
};

} // namespace zre
