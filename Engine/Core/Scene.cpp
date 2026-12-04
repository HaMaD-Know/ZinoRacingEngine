#include "Core/Scene.hpp"

#include <algorithm>
#include <limits>
#include <unordered_set>

namespace zre {

static JsonValue Vec3ToJson(const Vec3& v) {
    JsonValue arr = JsonValue::MakeArray();
    arr.PushBack(v.x);
    arr.PushBack(v.y);
    arr.PushBack(v.z);
    return arr;
}

static Vec3 JsonToVec3(const JsonValue& j, const Vec3& def) {
    const auto& arr = j.AsArray();
    if (arr.size() < 3) return def;
    return {arr[0].AsFloat(def.x), arr[1].AsFloat(def.y), arr[2].AsFloat(def.z)};
}

static const char* LightTypeToStr(LightType t) {
    switch (t) {
        case LightType::Directional: return "directional";
        case LightType::Point: return "point";
        case LightType::Spot: return "spot";
    }
    return "directional";
}

static LightType StrToLightType(const std::string& s) {
    if (s == "point") return LightType::Point;
    if (s == "spot") return LightType::Spot;
    return LightType::Directional;
}

static const char* ColliderShapeToStr(ColliderShape s) {
    switch (s) {
        case ColliderShape::Box: return "box";
        case ColliderShape::Sphere: return "sphere";
        case ColliderShape::Mesh: return "mesh";
    }
    return "box";
}

static ColliderShape StrToColliderShape(const std::string& s) {
    if (s == "sphere") return ColliderShape::Sphere;
    if (s == "mesh") return ColliderShape::Mesh;
    return ColliderShape::Box;
}

static JsonValue EntityToJson(const Entity& e) {
    JsonValue obj = JsonValue::MakeObject();
    obj["id"] = e.id;
    obj["name"] = e.name;
    obj["tag"] = e.tag;
    obj["parentId"] = e.parentId;
    obj["visible"] = e.visible;
    obj["locked"] = e.locked;

    JsonValue tr = JsonValue::MakeObject();
    tr["position"] = Vec3ToJson(e.transform.position);
    tr["rotationDeg"] = Vec3ToJson(e.transform.rotationDeg);
    tr["scale"] = Vec3ToJson(e.transform.scale);
    obj["transform"] = std::move(tr);

    if (e.meshRenderer) {
        JsonValue mr = JsonValue::MakeObject();
        mr["meshKey"] = e.meshRenderer->meshKey;
        mr["assetGuid"] = e.meshRenderer->assetGuid;
        obj["meshRenderer"] = std::move(mr);
    }
    if (e.material) {
        JsonValue mat = JsonValue::MakeObject();
        JsonValue bc = JsonValue::MakeArray();
        for (int i = 0; i < 4; ++i) bc.PushBack(e.material->baseColor[i]);
        mat["baseColor"] = std::move(bc);
        mat["metallic"] = e.material->metallic;
        mat["roughness"] = e.material->roughness;
        mat["clearcoat"] = e.material->clearcoat;
        JsonValue em = JsonValue::MakeArray();
        for (int i = 0; i < 3; ++i) em.PushBack(e.material->emissive[i]);
        mat["emissive"] = std::move(em);
        mat["doubleSided"] = e.material->doubleSided;
        obj["material"] = std::move(mat);
    }
    if (e.light) {
        JsonValue lt = JsonValue::MakeObject();
        lt["type"] = LightTypeToStr(e.light->type);
        JsonValue col = JsonValue::MakeArray();
        for (int i = 0; i < 3; ++i) col.PushBack(e.light->color[i]);
        lt["color"] = std::move(col);
        lt["intensity"] = e.light->intensity;
        lt["range"] = e.light->range;
        lt["castShadows"] = e.light->castShadows;
        obj["light"] = std::move(lt);
    }
    if (e.camera) {
        JsonValue cam = JsonValue::MakeObject();
        cam["fovDeg"] = e.camera->fovDeg;
        cam["nearClip"] = e.camera->nearClip;
        cam["farClip"] = e.camera->farClip;
        cam["isPlayCamera"] = e.camera->isPlayCamera;
        obj["camera"] = std::move(cam);
    }
    if (e.collider) {
        JsonValue col = JsonValue::MakeObject();
        col["shape"] = ColliderShapeToStr(e.collider->shape);
        col["halfExtents"] = Vec3ToJson(e.collider->halfExtents);
        col["isTrigger"] = e.collider->isTrigger;
        obj["collider"] = std::move(col);
    }
    if (e.vehicle) {
        JsonValue veh = JsonValue::MakeObject();
        veh["preset"] = e.vehicle->preset;
        veh["massKg"] = e.vehicle->massKg;
        veh["maxEngineForce"] = e.vehicle->maxEngineForce;
        veh["maxBrakeForce"] = e.vehicle->maxBrakeForce;
        veh["maxSteerDeg"] = e.vehicle->maxSteerDeg;
        veh["tireGrip"] = e.vehicle->tireGrip;
        veh["dragCoeff"] = e.vehicle->dragCoeff;
        veh["wheelbase"] = e.vehicle->wheelbase;
        obj["vehicle"] = std::move(veh);
    }
    return obj;
}

static bool JsonToEntity(const JsonValue& j, Entity& e) {
    if (!j.IsObject()) return false;
    e.id = j.Get("id").AsUInt64(0);
    if (e.id == 0) return false;
    e.name = j.Get("name").AsString("Entity");
    e.tag = j.Get("tag").AsString("Untagged");
    e.parentId = j.Get("parentId").AsUInt64(0);
    e.visible = j.Get("visible").AsBool(true);
    e.locked = j.Get("locked").AsBool(false);

    const auto& tr = j.Get("transform");
    e.transform.position = JsonToVec3(tr.Get("position"), {0, 0, 0});
    e.transform.rotationDeg = JsonToVec3(tr.Get("rotationDeg"), {0, 0, 0});
    e.transform.scale = JsonToVec3(tr.Get("scale"), {1, 1, 1});

    if (j.Has("meshRenderer")) {
        const auto& mr = j.Get("meshRenderer");
        MeshRendererComponent c;
        c.meshKey = mr.Get("meshKey").AsString("builtin:cube");
        c.assetGuid = mr.Get("assetGuid").AsString("");
        e.meshRenderer = std::move(c);
    }
    if (j.Has("material")) {
        const auto& mat = j.Get("material");
        MaterialComponent c;
        const auto& bc = mat.Get("baseColor").AsArray();
        if (bc.size() >= 4) {
            for (int i = 0; i < 4; ++i) c.baseColor[i] = bc[i].AsFloat(1.0f);
        }
        c.metallic = mat.Get("metallic").AsFloat(0.15f);
        c.roughness = mat.Get("roughness").AsFloat(0.45f);
        c.clearcoat = mat.Get("clearcoat").AsFloat(0.0f);
        const auto& em = mat.Get("emissive").AsArray();
        if (em.size() >= 3) {
            for (int i = 0; i < 3; ++i) c.emissive[i] = em[i].AsFloat(0.0f);
        }
        c.doubleSided = mat.Get("doubleSided").AsBool(false);
        e.material = std::move(c);
    }
    if (j.Has("light")) {
        const auto& lt = j.Get("light");
        LightComponent c;
        c.type = StrToLightType(lt.Get("type").AsString("directional"));
        const auto& col = lt.Get("color").AsArray();
        if (col.size() >= 3) {
            for (int i = 0; i < 3; ++i) c.color[i] = col[i].AsFloat(1.0f);
        }
        c.intensity = lt.Get("intensity").AsFloat(2.4f);
        c.range = lt.Get("range").AsFloat(30.0f);
        c.castShadows = lt.Get("castShadows").AsBool(true);
        e.light = std::move(c);
    }
    if (j.Has("camera")) {
        const auto& cam = j.Get("camera");
        CameraComponent c;
        c.fovDeg = cam.Get("fovDeg").AsFloat(60.0f);
        c.nearClip = cam.Get("nearClip").AsFloat(0.1f);
        c.farClip = cam.Get("farClip").AsFloat(1000.0f);
        c.isPlayCamera = cam.Get("isPlayCamera").AsBool(true);
        e.camera = std::move(c);
    }
    if (j.Has("collider")) {
        const auto& col = j.Get("collider");
        ColliderComponent c;
        c.shape = StrToColliderShape(col.Get("shape").AsString("box"));
        c.halfExtents = JsonToVec3(col.Get("halfExtents"), {0.5f, 0.5f, 0.5f});
        c.isTrigger = col.Get("isTrigger").AsBool(false);
        e.collider = std::move(c);
    }
    if (j.Has("vehicle")) {
        const auto& veh = j.Get("vehicle");
        VehicleComponent c;
        c.preset = veh.Get("preset").AsString("Balanced");
        c.massKg = veh.Get("massKg").AsFloat(1350.0f);
        c.maxEngineForce = veh.Get("maxEngineForce").AsFloat(9500.0f);
        c.maxBrakeForce = veh.Get("maxBrakeForce").AsFloat(12000.0f);
        c.maxSteerDeg = veh.Get("maxSteerDeg").AsFloat(32.0f);
        c.tireGrip = veh.Get("tireGrip").AsFloat(1.05f);
        c.dragCoeff = veh.Get("dragCoeff").AsFloat(0.32f);
        c.wheelbase = veh.Get("wheelbase").AsFloat(2.72f);
        e.vehicle = std::move(c);
    }
    return true;
}

void Scene::Clear() {
    entities_.clear();
    nextEntityId_ = 1;
}

void Scene::LoadTemplate(const std::string& tmplName) {
    Clear();
    templateName = tmplName;
    name = "MainScene";

    // Sun light
    auto& sun = CreateEntity("Sun Light");
    sun.transform.position = {12.0f, 22.0f, 10.0f};
    sun.transform.rotationDeg = {-52.0f, 32.0f, 0.0f};
    sun.light = LightComponent{LightType::Directional, {1.0f, 0.96f, 0.90f}, 2.8f, 100.0f, true};

    if (tmplName == "Empty Scene") {
        auto& cam = CreateEntity("Main Camera");
        cam.transform.position = {0.0f, 3.0f, -8.0f};
        cam.camera = CameraComponent{60.0f, 0.1f, 1000.0f, true};
        return;
    }

    // Procedural Track & Terrain
    auto& track = CreateEntity("Active Track");
    track.tag = "Track";
    track.meshRenderer = MeshRendererComponent{"track:active", ""};
    MaterialComponent trackMat;
    trackMat.baseColor[0] = 1.0f; trackMat.baseColor[1] = 1.0f; trackMat.baseColor[2] = 1.0f; trackMat.baseColor[3] = 1.0f;
    trackMat.metallic = 0.04f;
    trackMat.roughness = 0.72f;
    track.material = trackMat;
    track.collider = ColliderComponent{ColliderShape::Mesh, {60.0f, 1.0f, 60.0f}, false};

    auto& terrain = CreateEntity("Terrain");
    terrain.tag = "Environment";
    terrain.meshRenderer = MeshRendererComponent{"world:terrain", ""};
    MaterialComponent terrainMat;
    terrainMat.baseColor[0] = 1.0f; terrainMat.baseColor[1] = 1.0f; terrainMat.baseColor[2] = 1.0f; terrainMat.baseColor[3] = 1.0f;
    terrainMat.metallic = 0.0f;
    terrainMat.roughness = 0.92f;
    terrain.material = terrainMat;

    // Player Race Car
    auto& car = CreateEntity("Player GT Car");
    car.tag = "Player";
    if (tmplName == "Drift Course") {
        car.transform.position = {0.0f, 0.0f, 4.0f};
    } else if (tmplName == "Drag Strip") {
        car.transform.position = {0.0f, 0.0f, -6.0f};
    } else {
        car.transform.position = {0.0f, 0.0f, -48.0f};
        car.transform.rotationDeg = {0.0f, 90.0f, 0.0f};
    }
    car.meshRenderer = MeshRendererComponent{"builtin:sample_car", ""};
    MaterialComponent carMat;
    if (tmplName == "Drift Course") {
        carMat.baseColor[0] = 0.95f; carMat.baseColor[1] = 0.52f; carMat.baseColor[2] = 0.12f;
    } else if (tmplName == "Drag Strip") {
        carMat.baseColor[0] = 0.16f; carMat.baseColor[1] = 0.55f; carMat.baseColor[2] = 0.96f;
    } else {
        carMat.baseColor[0] = 0.88f; carMat.baseColor[1] = 0.14f; carMat.baseColor[2] = 0.18f;
    }
    carMat.baseColor[3] = 1.0f;
    carMat.metallic = 0.42f;
    carMat.roughness = 0.22f;
    carMat.clearcoat = 0.85f;
    car.material = carMat;
    car.collider = ColliderComponent{ColliderShape::Box, {0.98f, 0.65f, 2.2f}, false};

    VehicleComponent vc;
    if (tmplName == "Drift Course") {
        vc.preset = "Drift";
        vc.tireGrip = 0.68f;
        vc.maxEngineForce = 11500.0f;
        vc.maxSteerDeg = 42.0f;
    } else if (tmplName == "Drag Strip") {
        vc.preset = "Drag";
        vc.tireGrip = 1.35f;
        vc.maxEngineForce = 16000.0f;
        vc.maxSteerDeg = 22.0f;
    } else if (tmplName == "Circuit Racing") {
        vc.preset = "Simulation";
        vc.tireGrip = 1.22f;
        vc.maxEngineForce = 10800.0f;
    } else {
        vc.preset = "Balanced";
    }
    car.vehicle = vc;

    // Chase Camera child of car
    auto& cam = CreateEntity("Chase Camera", car.id);
    cam.transform.position = {0.0f, 2.5f, -6.2f};
    cam.transform.rotationDeg = {-12.0f, 0.0f, 0.0f};
    cam.camera = CameraComponent{62.0f, 0.1f, 1000.0f, true};

    // Start Gate + trackside point light
    auto& gateGroup = CreateEntity("Start Gate");
    if (tmplName == "Drift Course" || tmplName == "Drag Strip") {
        gateGroup.transform.position = {0.0f, 0.0f, 0.0f};
        gateGroup.transform.rotationDeg = {0.0f, 0.0f, 0.0f};
    } else {
        gateGroup.transform.position = {0.0f, 0.0f, -48.0f};
        gateGroup.transform.rotationDeg = {0.0f, 90.0f, 0.0f};
    }

    auto& leftPillar = CreateEntity("Gate Pillar Left", gateGroup.id);
    leftPillar.transform.position = {-8.2f, 2.5f, 0.0f};
    leftPillar.transform.scale = {0.7f, 5.0f, 0.7f};
    leftPillar.meshRenderer = MeshRendererComponent{"builtin:cube", ""};
    leftPillar.material = MaterialComponent{{0.18f, 0.20f, 0.24f, 1.0f}, 0.6f, 0.35f, 0.0f, {0,0,0}, false};

    auto& rightPillar = CreateEntity("Gate Pillar Right", gateGroup.id);
    rightPillar.transform.position = {8.2f, 2.5f, 0.0f};
    rightPillar.transform.scale = {0.7f, 5.0f, 0.7f};
    rightPillar.meshRenderer = MeshRendererComponent{"builtin:cube", ""};
    rightPillar.material = MaterialComponent{{0.18f, 0.20f, 0.24f, 1.0f}, 0.6f, 0.35f, 0.0f, {0,0,0}, false};

    auto& banner = CreateEntity("Start Banner", gateGroup.id);
    banner.transform.position = {0.0f, 4.8f, 0.0f};
    banner.transform.scale = {17.1f, 0.9f, 0.6f};
    banner.meshRenderer = MeshRendererComponent{"builtin:cube", ""};
    banner.material = MaterialComponent{{0.85f, 0.14f, 0.18f, 1.0f}, 0.1f, 0.45f, 0.0f, {0.15f, 0.02f, 0.02f}, false};

    auto& gateLight = CreateEntity("Start Gantry Light", gateGroup.id);
    gateLight.transform.position = {0.0f, 4.2f, 0.0f};
    gateLight.light = LightComponent{LightType::Point, {1.0f, 0.88f, 0.70f}, 3.6f, 28.0f, false};

    // Apex marker cones
    for (int i = 0; i < 3; ++i) {
        auto& cone = CreateEntity("Apex Cone " + std::to_string(i + 1));
        cone.transform.position = {7.2f, 0.45f, 10.0f + static_cast<float>(i) * 8.0f};
        cone.transform.scale = {0.65f, 0.9f, 0.65f};
        cone.meshRenderer = MeshRendererComponent{"builtin:cone", ""};
        cone.material = MaterialComponent{{0.98f, 0.45f, 0.06f, 1.0f}, 0.05f, 0.4f, 0.0f, {0,0,0}, false};
    }
}

uint64_t Scene::AllocateEntityId() {
    return nextEntityId_++;
}

Entity& Scene::CreateEntity(const std::string& entityName, uint64_t parentId) {
    Entity e;
    e.id = AllocateEntityId();
    e.name = entityName;
    e.parentId = parentId;
    entities_.push_back(std::move(e));
    return entities_.back();
}

bool Scene::InsertEntityExact(const Entity& entity) {
    if (entity.id == 0 || FindEntity(entity.id) != nullptr) return false;
    entities_.push_back(entity);
    if (entity.id >= nextEntityId_) {
        nextEntityId_ = entity.id + 1;
    }
    return true;
}

bool Scene::RemoveEntityRecursive(uint64_t id) {
    if (!FindEntity(id)) return false;
    std::vector<uint64_t> toRemove;
    toRemove.push_back(id);
    for (size_t i = 0; i < toRemove.size(); ++i) {
        uint64_t cur = toRemove[i];
        for (const auto& e : entities_) {
            if (e.parentId == cur) {
                toRemove.push_back(e.id);
            }
        }
    }
    std::unordered_set<uint64_t> removeSet(toRemove.begin(), toRemove.end());
    entities_.erase(
        std::remove_if(entities_.begin(), entities_.end(), [&](const Entity& e) {
            return removeSet.count(e.id) > 0;
        }),
        entities_.end());
    return true;
}

Entity* Scene::FindEntity(uint64_t id) {
    for (auto& e : entities_) {
        if (e.id == id) return &e;
    }
    return nullptr;
}

const Entity* Scene::FindEntity(uint64_t id) const {
    for (const auto& e : entities_) {
        if (e.id == id) return &e;
    }
    return nullptr;
}

bool Scene::IsDescendant(uint64_t potentialChildId, uint64_t potentialAncestorId) const {
    uint64_t cur = potentialChildId;
    std::unordered_set<uint64_t> visited;
    while (cur != 0) {
        if (cur == potentialAncestorId) return true;
        if (!visited.insert(cur).second) break;
        const Entity* e = FindEntity(cur);
        if (!e) break;
        cur = e->parentId;
    }
    return false;
}

bool Scene::ReparentEntity(uint64_t id, uint64_t newParentId) {
    Entity* e = FindEntity(id);
    if (!e) return false;
    if (newParentId != 0) {
        if (newParentId == id) return false;
        if (!FindEntity(newParentId)) return false;
        if (IsDescendant(newParentId, id)) return false;
    }
    e->parentId = newParentId;
    return true;
}

Mat4 Scene::GetWorldMatrix(uint64_t id) const {
    const Entity* e = FindEntity(id);
    if (!e) return Mat4::Identity();
    Mat4 local = Mat4::TRS(e->transform.position, e->transform.rotationDeg, e->transform.scale);
    if (e->parentId == 0) return local;

    // Cycle guard up to 64 levels
    Mat4 accum = local;
    uint64_t pid = e->parentId;
    int guard = 0;
    while (pid != 0 && guard++ < 64) {
        const Entity* p = FindEntity(pid);
        if (!p) break;
        Mat4 pm = Mat4::TRS(p->transform.position, p->transform.rotationDeg, p->transform.scale);
        accum = pm * accum;
        pid = p->parentId;
    }
    return accum;
}

bool Scene::IsEffectivelyVisible(uint64_t id) const {
    uint64_t cur = id;
    int guard = 0;
    while (cur != 0 && guard++ < 64) {
        const Entity* e = FindEntity(cur);
        if (!e) return false;
        if (!e->visible) return false;
        cur = e->parentId;
    }
    return true;
}

uint64_t Scene::DuplicateEntity(uint64_t id) {
    const Entity* src = FindEntity(id);
    if (!src) return 0;
    Entity copy = *src;
    copy.id = AllocateEntityId();
    copy.name = src->name + " Copy";
    copy.transform.position.x += 1.5f;
    entities_.push_back(copy);
    return copy.id;
}

uint64_t Scene::PickEntity(const Ray& ray, const MeshLibrary& meshes) const {
    uint64_t bestId = 0;
    float bestT = std::numeric_limits<float>::max();

    for (const auto& e : entities_) {
        if (!IsEffectivelyVisible(e.id) || e.locked) continue;
        if (!e.meshRenderer) continue;
        const MeshData* mesh = meshes.FindMesh(e.meshRenderer->meshKey);
        if (!mesh || !mesh->bounds.IsValid()) continue;

        Mat4 world = GetWorldMatrix(e.id);
        Mat4 invWorld;
        if (world.Inverse(invWorld)) {
            Ray localRay;
            localRay.origin = invWorld.TransformPoint(ray.origin);
            localRay.dir = Normalize(invWorld.TransformDirection(ray.dir));
            float localT = 0.0f;
            if (IntersectRayAABB(localRay, mesh->bounds, localT)) {
                Vec3 worldHit = world.TransformPoint(localRay.origin + localRay.dir * localT);
                float worldDist = Length(worldHit - ray.origin);
                if (worldDist < bestT) {
                    bestT = worldDist;
                    bestId = e.id;
                }
            }
        }
    }
    return bestId;
}

JsonValue Scene::ToJson() const {
    JsonValue root = JsonValue::MakeObject();
    root["name"] = name;
    root["templateName"] = templateName;
    root["nextEntityId"] = nextEntityId_;
    JsonValue arr = JsonValue::MakeArray();
    for (const auto& e : entities_) {
        arr.PushBack(EntityToJson(e));
    }
    root["entities"] = std::move(arr);
    return root;
}

bool Scene::FromJson(const JsonValue& json) {
    if (!json.IsObject()) return false;
    Clear();
    name = json.Get("name").AsString("MainScene");
    templateName = json.Get("templateName").AsString("Test Track");
    uint64_t maxId = 0;
    for (const auto& ej : json.Get("entities").AsArray()) {
        Entity e;
        if (JsonToEntity(ej, e)) {
            if (e.id > maxId) maxId = e.id;
            entities_.push_back(std::move(e));
        }
    }
    nextEntityId_ = std::max(json.Get("nextEntityId").AsUInt64(maxId + 1), maxId + 1);
    return true;
}

std::string Scene::GetTreeJson() const {
    JsonValue arr = JsonValue::MakeArray();
    for (const auto& e : entities_) {
        arr.PushBack(EntityToJson(e));
    }
    return arr.Dump(0);
}

std::string Scene::GetEntityJson(uint64_t id) const {
    const Entity* e = FindEntity(id);
    if (!e) return "{}";
    return EntityToJson(*e).Dump(0);
}

std::string Scene::GetRenderListJson(const MeshLibrary& meshes) const {
    JsonValue out = JsonValue::MakeObject();
    JsonValue items = JsonValue::MakeArray();
    JsonValue lights = JsonValue::MakeArray();

    for (const auto& e : entities_) {
        if (!IsEffectivelyVisible(e.id)) continue;
        Mat4 world = GetWorldMatrix(e.id);

        if (e.meshRenderer) {
            const MeshData* mesh = meshes.FindMesh(e.meshRenderer->meshKey);
            if (mesh) {
                JsonValue it = JsonValue::MakeObject();
                it["id"] = e.id;
                it["meshKey"] = e.meshRenderer->meshKey;

                JsonValue mArr = JsonValue::MakeArray();
                for (int i = 0; i < 16; ++i) mArr.PushBack(world.m[i]);
                it["worldMatrix"] = std::move(mArr);

                MaterialComponent mat = e.material.value_or(MaterialComponent{});
                JsonValue bc = JsonValue::MakeArray();
                for (int i = 0; i < 4; ++i) bc.PushBack(mat.baseColor[i]);
                it["baseColor"] = std::move(bc);
                it["metallic"] = mat.metallic;
                it["roughness"] = mat.roughness;
                it["clearcoat"] = mat.clearcoat;
                JsonValue em = JsonValue::MakeArray();
                for (int i = 0; i < 3; ++i) em.PushBack(mat.emissive[i]);
                it["emissive"] = std::move(em);

                items.PushBack(std::move(it));
            }
        }
        if (e.light) {
            JsonValue lj = JsonValue::MakeObject();
            lj["type"] = LightTypeToStr(e.light->type);
            lj["position"] = Vec3ToJson(world.TransformPoint({0, 0, 0}));
            Vec3 fwd = Normalize(Quat::FromEulerDeg(e.transform.rotationDeg).Rotate({0, 0, 1}));
            lj["direction"] = Vec3ToJson(fwd);
            JsonValue col = JsonValue::MakeArray();
            for (int i = 0; i < 3; ++i) col.PushBack(e.light->color[i]);
            lj["color"] = std::move(col);
            lj["intensity"] = e.light->intensity;
            lights.PushBack(std::move(lj));
        }
    }

    out["items"] = std::move(items);
    out["lights"] = std::move(lights);
    return out.Dump(0);
}

} // namespace zre
