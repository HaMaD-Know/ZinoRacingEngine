#include "Core/Mesh.hpp"

#include <cmath>

namespace zre {

void MeshData::RecalculateBounds() {
    bounds = AABB{};
    for (const auto& v : vertices) {
        bounds.Expand({v.pos[0], v.pos[1], v.pos[2]});
    }
}

void MeshData::RecalculateFlatNormalsIfZero() {
    bool anyNormal = false;
    for (const auto& v : vertices) {
        float l = v.normal[0] * v.normal[0] + v.normal[1] * v.normal[1] + v.normal[2] * v.normal[2];
        if (l > 1e-4f) {
            anyNormal = true;
            break;
        }
    }
    if (anyNormal) return;

    for (size_t i = 0; i + 2 < indices.size(); i += 3) {
        auto& v0 = vertices[indices[i]];
        auto& v1 = vertices[indices[i + 1]];
        auto& v2 = vertices[indices[i + 2]];
        Vec3 p0{v0.pos[0], v0.pos[1], v0.pos[2]};
        Vec3 p1{v1.pos[0], v1.pos[1], v1.pos[2]};
        Vec3 p2{v2.pos[0], v2.pos[1], v2.pos[2]};
        Vec3 n = Normalize(Cross(p1 - p0, p2 - p0));
        if (LengthSq(n) < 1e-6f) n = {0.0f, 1.0f, 0.0f};
        for (Vertex* vp : {&v0, &v1, &v2}) {
            vp->normal[0] += n.x;
            vp->normal[1] += n.y;
            vp->normal[2] += n.z;
        }
    }
    for (auto& v : vertices) {
        Vec3 n = Normalize({v.normal[0], v.normal[1], v.normal[2]});
        if (LengthSq(n) < 1e-6f) n = {0.0f, 1.0f, 0.0f};
        v.normal[0] = n.x;
        v.normal[1] = n.y;
        v.normal[2] = n.z;
    }
}

static void AppendBox(MeshData& mesh, const Vec3& center, const Vec3& size,
                      const Vec4& color, const Vec3& tiltDeg = {0, 0, 0}) {
    Vec3 h = size * 0.5f;
    Quat rot = Quat::FromEulerDeg(tiltDeg);

    struct Face {
        Vec3 n;
        Vec3 t;
        Vec3 b;
    };
    const Face faces[6] = {
        {{0, 0, 1}, {1, 0, 0}, {0, 1, 0}},
        {{0, 0, -1}, {-1, 0, 0}, {0, 1, 0}},
        {{1, 0, 0}, {0, 0, -1}, {0, 1, 0}},
        {{-1, 0, 0}, {0, 0, 1}, {0, 1, 0}},
        {{0, 1, 0}, {1, 0, 0}, {0, 0, -1}},
        {{0, -1, 0}, {1, 0, 0}, {0, 0, 1}}
    };

    for (const auto& f : faces) {
        uint32_t base = static_cast<uint32_t>(mesh.vertices.size());
        Vec3 nRot = rot.Rotate(f.n);
        Vec3 p[4] = {
            f.n * (Dot(f.n, h) >= 0 ? std::abs(Dot(f.n, h)) : 0.0f) - f.t * std::abs(Dot(f.t, h)) - f.b * std::abs(Dot(f.b, h)),
            f.n * std::abs(Dot(f.n, h)) + f.t * std::abs(Dot(f.t, h)) - f.b * std::abs(Dot(f.b, h)),
            f.n * std::abs(Dot(f.n, h)) + f.t * std::abs(Dot(f.t, h)) + f.b * std::abs(Dot(f.b, h)),
            f.n * std::abs(Dot(f.n, h)) - f.t * std::abs(Dot(f.t, h)) + f.b * std::abs(Dot(f.b, h))
        };
        const float uvs[4][2] = {{0, 0}, {1, 0}, {1, 1}, {0, 1}};
        for (int i = 0; i < 4; ++i) {
            Vec3 wp = center + rot.Rotate(p[i]);
            mesh.vertices.push_back(Vertex{
                {wp.x, wp.y, wp.z},
                {nRot.x, nRot.y, nRot.z},
                {uvs[i][0], uvs[i][1]},
                {color.x, color.y, color.z, color.w}
            });
        }
        mesh.indices.push_back(base + 0);
        mesh.indices.push_back(base + 1);
        mesh.indices.push_back(base + 2);
        mesh.indices.push_back(base + 0);
        mesh.indices.push_back(base + 2);
        mesh.indices.push_back(base + 3);
    }
}

static void AppendCylinder(MeshData& mesh, const Vec3& center, float radius, float height,
                           int segments, const Vec4& color, const Vec3& rotDeg = {0, 0, 0}) {
    Quat rot = Quat::FromEulerDeg(rotDeg);
    float halfH = height * 0.5f;

    uint32_t sideBase = static_cast<uint32_t>(mesh.vertices.size());
    for (int i = 0; i <= segments; ++i) {
        float u = static_cast<float>(i) / static_cast<float>(segments);
        float ang = u * 2.0f * kPi;
        float ca = std::cos(ang);
        float sa = std::sin(ang);
        Vec3 n = rot.Rotate({ca, 0.0f, sa});
        Vec3 pTop = center + rot.Rotate({ca * radius, halfH, sa * radius});
        Vec3 pBot = center + rot.Rotate({ca * radius, -halfH, sa * radius});

        mesh.vertices.push_back(Vertex{{pBot.x, pBot.y, pBot.z}, {n.x, n.y, n.z}, {u, 0.0f}, {color.x, color.y, color.z, color.w}});
        mesh.vertices.push_back(Vertex{{pTop.x, pTop.y, pTop.z}, {n.x, n.y, n.z}, {u, 1.0f}, {color.x, color.y, color.z, color.w}});
    }
    for (int i = 0; i < segments; ++i) {
        uint32_t b0 = sideBase + static_cast<uint32_t>(i * 2);
        uint32_t t0 = b0 + 1;
        uint32_t b1 = b0 + 2;
        uint32_t t1 = b0 + 3;
        mesh.indices.push_back(b0);
        mesh.indices.push_back(b1);
        mesh.indices.push_back(t1);
        mesh.indices.push_back(b0);
        mesh.indices.push_back(t1);
        mesh.indices.push_back(t0);
    }

    // Top & bottom caps
    for (int cap = 0; cap < 2; ++cap) {
        float y = cap == 0 ? halfH : -halfH;
        Vec3 n = rot.Rotate({0.0f, cap == 0 ? 1.0f : -1.0f, 0.0f});
        uint32_t cIdx = static_cast<uint32_t>(mesh.vertices.size());
        Vec3 cp = center + rot.Rotate({0.0f, y, 0.0f});
        mesh.vertices.push_back(Vertex{{cp.x, cp.y, cp.z}, {n.x, n.y, n.z}, {0.5f, 0.5f}, {color.x, color.y, color.z, color.w}});
        for (int i = 0; i <= segments; ++i) {
            float ang = static_cast<float>(i) / static_cast<float>(segments) * 2.0f * kPi;
            float ca = std::cos(ang);
            float sa = std::sin(ang);
            Vec3 p = center + rot.Rotate({ca * radius, y, sa * radius});
            mesh.vertices.push_back(Vertex{{p.x, p.y, p.z}, {n.x, n.y, n.z}, {0.5f + 0.5f * ca, 0.5f + 0.5f * sa}, {color.x, color.y, color.z, color.w}});
        }
        for (int i = 0; i < segments; ++i) {
            if (cap == 0) {
                mesh.indices.push_back(cIdx);
                mesh.indices.push_back(cIdx + 1 + i + 1);
                mesh.indices.push_back(cIdx + 1 + i);
            } else {
                mesh.indices.push_back(cIdx);
                mesh.indices.push_back(cIdx + 1 + i);
                mesh.indices.push_back(cIdx + 1 + i + 1);
            }
        }
    }
}

MeshLibrary::MeshLibrary() {
    RegisterBuiltinMeshes();
}

void MeshLibrary::RegisterBuiltinMeshes() {
    RegisterMesh("builtin:cube", CreateCube(1.0f));
    RegisterMesh("builtin:sphere", CreateSphere(0.5f, 18, 28));
    RegisterMesh("builtin:plane", CreatePlane(10.0f, 10.0f));
    RegisterMesh("builtin:cylinder", CreateCylinder(0.5f, 1.0f, 24));
    RegisterMesh("builtin:cone", CreateCone(0.5f, 1.0f, 24));
    RegisterMesh("builtin:track_pad", CreateTrackPad(18.0f, 80.0f));
    RegisterMesh("builtin:sample_car", CreateSampleRaceCar());
}

void MeshLibrary::RegisterMesh(const std::string& key, MeshData mesh) {
    mesh.key = key;
    mesh.RecalculateBounds();
    meshes_[key] = std::move(mesh);
}

const MeshData* MeshLibrary::FindMesh(const std::string& key) const {
    auto it = meshes_.find(key);
    return it != meshes_.end() ? &it->second : nullptr;
}

bool MeshLibrary::HasMesh(const std::string& key) const {
    return meshes_.find(key) != meshes_.end();
}

std::vector<std::string> MeshLibrary::ListKeys() const {
    std::vector<std::string> out;
    out.reserve(meshes_.size());
    for (const auto& [k, _] : meshes_) out.push_back(k);
    return out;
}

MeshData MeshLibrary::CreateCube(float size) {
    MeshData m;
    m.key = "builtin:cube";
    m.name = "Cube";
    AppendBox(m, {0, 0, 0}, {size, size, size}, {1, 1, 1, 1});
    m.RecalculateBounds();
    return m;
}

MeshData MeshLibrary::CreateSphere(float radius, int rings, int sectors) {
    MeshData m;
    m.key = "builtin:sphere";
    m.name = "Sphere";
    for (int r = 0; r <= rings; ++r) {
        float v = static_cast<float>(r) / static_cast<float>(rings);
        float phi = v * kPi;
        for (int s = 0; s <= sectors; ++s) {
            float u = static_cast<float>(s) / static_cast<float>(sectors);
            float theta = u * 2.0f * kPi;
            float x = std::sin(phi) * std::cos(theta);
            float y = std::cos(phi);
            float z = std::sin(phi) * std::sin(theta);
            m.vertices.push_back(Vertex{
                {x * radius, y * radius, z * radius},
                {x, y, z},
                {u, v},
                {1, 1, 1, 1}
            });
        }
    }
    int stride = sectors + 1;
    for (int r = 0; r < rings; ++r) {
        for (int s = 0; s < sectors; ++s) {
            uint32_t i0 = static_cast<uint32_t>(r * stride + s);
            uint32_t i1 = i0 + 1;
            uint32_t i2 = i0 + stride;
            uint32_t i3 = i2 + 1;
            m.indices.push_back(i0);
            m.indices.push_back(i1);
            m.indices.push_back(i2);
            m.indices.push_back(i1);
            m.indices.push_back(i3);
            m.indices.push_back(i2);
        }
    }
    m.RecalculateBounds();
    return m;
}

MeshData MeshLibrary::CreatePlane(float width, float depth) {
    MeshData m;
    m.key = "builtin:plane";
    m.name = "Plane";
    float hw = width * 0.5f;
    float hd = depth * 0.5f;
    m.vertices = {
        {{-hw, 0.0f, -hd}, {0, 1, 0}, {0, 0}, {1, 1, 1, 1}},
        {{ hw, 0.0f, -hd}, {0, 1, 0}, {1, 0}, {1, 1, 1, 1}},
        {{ hw, 0.0f,  hd}, {0, 1, 0}, {1, 1}, {1, 1, 1, 1}},
        {{-hw, 0.0f,  hd}, {0, 1, 0}, {0, 1}, {1, 1, 1, 1}}
    };
    m.indices = {0, 2, 1, 0, 3, 2};
    m.RecalculateBounds();
    return m;
}

MeshData MeshLibrary::CreateCylinder(float radius, float height, int segments) {
    MeshData m;
    m.key = "builtin:cylinder";
    m.name = "Cylinder";
    AppendCylinder(m, {0, 0, 0}, radius, height, segments, {1, 1, 1, 1});
    m.RecalculateBounds();
    return m;
}

MeshData MeshLibrary::CreateCone(float radius, float height, int segments) {
    MeshData m;
    m.key = "builtin:cone";
    m.name = "Cone";
    float halfH = height * 0.5f;
    uint32_t apexIdx = 0;
    m.vertices.push_back(Vertex{{0, halfH, 0}, {0, 1, 0}, {0.5f, 1.0f}, {1, 1, 1, 1}});
    for (int i = 0; i <= segments; ++i) {
        float u = static_cast<float>(i) / static_cast<float>(segments);
        float ang = u * 2.0f * kPi;
        float ca = std::cos(ang);
        float sa = std::sin(ang);
        Vec3 n = Normalize({ca, radius / height, sa});
        m.vertices.push_back(Vertex{{ca * radius, -halfH, sa * radius}, {n.x, n.y, n.z}, {u, 0}, {1, 1, 1, 1}});
    }
    for (int i = 0; i < segments; ++i) {
        m.indices.push_back(apexIdx);
        m.indices.push_back(1 + i + 1);
        m.indices.push_back(1 + i);
    }
    // Bottom cap
    uint32_t cIdx = static_cast<uint32_t>(m.vertices.size());
    m.vertices.push_back(Vertex{{0, -halfH, 0}, {0, -1, 0}, {0.5f, 0.5f}, {1, 1, 1, 1}});
    for (int i = 0; i <= segments; ++i) {
        float ang = static_cast<float>(i) / static_cast<float>(segments) * 2.0f * kPi;
        float ca = std::cos(ang);
        float sa = std::sin(ang);
        m.vertices.push_back(Vertex{{ca * radius, -halfH, sa * radius}, {0, -1, 0}, {0.5f + 0.5f * ca, 0.5f + 0.5f * sa}, {1, 1, 1, 1}});
    }
    for (int i = 0; i < segments; ++i) {
        m.indices.push_back(cIdx);
        m.indices.push_back(cIdx + 1 + i);
        m.indices.push_back(cIdx + 1 + i + 1);
    }
    m.RecalculateBounds();
    return m;
}

MeshData MeshLibrary::CreateTrackPad(float width, float length) {
    MeshData m;
    m.key = "builtin:track_pad";
    m.name = "Test Track Pad";

    // Dark asphalt main slab (top face flush at Y = 0)
    AppendBox(m, {0.0f, -0.15f, 0.0f}, {width, 0.30f, length}, {0.20f, 0.21f, 0.23f, 1.0f});

    // Red/white apex curbs along left and right edges
    float curbW = 0.85f;
    float curbX = width * 0.5f + curbW * 0.5f;
    int segments = 16;
    float segLen = length / static_cast<float>(segments);
    for (int i = 0; i < segments; ++i) {
        float z = -length * 0.5f + (static_cast<float>(i) + 0.5f) * segLen;
        Vec4 curbColor = (i % 2 == 0) ? Vec4{0.85f, 0.16f, 0.18f, 1.0f} : Vec4{0.93f, 0.94f, 0.96f, 1.0f};
        AppendBox(m, {-curbX, -0.10f, z}, {curbW, 0.22f, segLen * 0.96f}, curbColor);
        AppendBox(m, { curbX, -0.10f, z}, {curbW, 0.22f, segLen * 0.96f}, curbColor);
    }

    // Center dashed racing line & start/finish strip
    for (int i = -6; i <= 6; ++i) {
        if (i == 0) continue;
        AppendBox(m, {0.0f, 0.006f, static_cast<float>(i) * 5.0f}, {0.24f, 0.012f, 2.2f}, {0.92f, 0.88f, 0.35f, 1.0f});
    }
    // Start/Finish checkered bar at Z = 0
    int checks = 10;
    float cw = (width - 1.5f) / static_cast<float>(checks);
    for (int i = 0; i < checks; ++i) {
        float x = -((width - 1.5f) * 0.5f) + (static_cast<float>(i) + 0.5f) * cw;
        Vec4 c0 = (i % 2 == 0) ? Vec4{0.96f, 0.96f, 0.98f, 1.0f} : Vec4{0.08f, 0.08f, 0.09f, 1.0f};
        Vec4 c1 = (i % 2 == 0) ? Vec4{0.08f, 0.08f, 0.09f, 1.0f} : Vec4{0.96f, 0.96f, 0.98f, 1.0f};
        AppendBox(m, {x, 0.008f, -0.45f}, {cw, 0.014f, 0.85f}, c0);
        AppendBox(m, {x, 0.008f,  0.45f}, {cw, 0.014f, 0.85f}, c1);
    }

    m.RecalculateBounds();
    return m;
}

MeshData MeshLibrary::CreateSampleRaceCar() {
    MeshData m;
    m.key = "builtin:sample_car";
    m.name = "ZRE GT Prototype";

    // Forward is +Z, Up is +Y, Right is +X. Wheels touch Y = 0.
    const Vec4 bodyPaint{0.95f, 0.96f, 0.98f, 1.0f};   // Tinted by Material baseColor
    const Vec4 carbon{0.11f, 0.12f, 0.14f, 1.0f};
    const Vec4 glass{0.12f, 0.17f, 0.24f, 1.0f};
    const Vec4 tire{0.08f, 0.08f, 0.09f, 1.0f};
    const Vec4 alloy{0.72f, 0.75f, 0.80f, 1.0f};
    const Vec4 headlight{0.98f, 0.96f, 0.85f, 1.0f};
    const Vec4 taillight{0.95f, 0.14f, 0.16f, 1.0f};

    // Lower chassis tub & side skirts
    AppendBox(m, {0.0f, 0.42f, 0.0f}, {1.88f, 0.42f, 4.30f}, bodyPaint);
    // Front hood sloped nose
    AppendBox(m, {0.0f, 0.56f, 1.32f}, {1.76f, 0.24f, 1.55f}, bodyPaint, {7.0f, 0.0f, 0.0f});
    // Carbon front splitter
    AppendBox(m, {0.0f, 0.20f, 2.12f}, {1.94f, 0.07f, 0.45f}, carbon);
    // Side aero skirts
    AppendBox(m, {-0.96f, 0.23f, 0.0f}, {0.10f, 0.09f, 2.25f}, carbon);
    AppendBox(m, { 0.96f, 0.23f, 0.0f}, {0.10f, 0.09f, 2.25f}, carbon);

    // Cabin / cockpit canopy
    AppendBox(m, {0.0f, 0.88f, -0.16f}, {1.46f, 0.46f, 1.85f}, glass);
    // Roof cap
    AppendBox(m, {0.0f, 1.11f, -0.22f}, {1.34f, 0.09f, 1.30f}, bodyPaint);
    // Rear engine deck
    AppendBox(m, {0.0f, 0.66f, -1.42f}, {1.78f, 0.26f, 1.35f}, bodyPaint, {-4.0f, 0.0f, 0.0f});
    // Rear diffuser
    AppendBox(m, {0.0f, 0.24f, -2.08f}, {1.80f, 0.18f, 0.32f}, carbon);

    // GT Rear Wing + twin uprights
    AppendBox(m, {-0.54f, 0.96f, -1.88f}, {0.06f, 0.46f, 0.22f}, carbon);
    AppendBox(m, { 0.54f, 0.96f, -1.88f}, {0.06f, 0.46f, 0.22f}, carbon);
    AppendBox(m, {0.0f, 1.20f, -1.94f}, {1.92f, 0.06f, 0.34f}, carbon, {5.0f, 0.0f, 0.0f});
    // Wing endplates
    AppendBox(m, {-0.97f, 1.18f, -1.94f}, {0.04f, 0.24f, 0.42f}, bodyPaint);
    AppendBox(m, { 0.97f, 1.18f, -1.94f}, {0.04f, 0.24f, 0.42f}, bodyPaint);

    // Headlights & Taillights
    AppendBox(m, {-0.66f, 0.52f, 2.13f}, {0.36f, 0.11f, 0.06f}, headlight);
    AppendBox(m, { 0.66f, 0.52f, 2.13f}, {0.36f, 0.11f, 0.06f}, headlight);
    AppendBox(m, {0.0f, 0.58f, -2.14f}, {1.62f, 0.09f, 0.06f}, taillight);

    // 4 Wheels (radius 0.34, width 0.28)
    const Vec3 wheelPos[4] = {
        {-0.88f, 0.34f,  1.36f}, // Front Left
        { 0.88f, 0.34f,  1.36f}, // Front Right
        {-0.90f, 0.34f, -1.34f}, // Rear Left
        { 0.90f, 0.34f, -1.34f}  // Rear Right
    };
    for (const auto& wp : wheelPos) {
        AppendCylinder(m, wp, 0.34f, 0.28f, 20, tire, {0.0f, 0.0f, 90.0f});
        AppendCylinder(m, wp, 0.21f, 0.30f, 14, alloy, {0.0f, 0.0f, 90.0f});
    }

    m.RecalculateBounds();
    return m;
}

} // namespace zre
