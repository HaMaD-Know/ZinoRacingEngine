#pragma once

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <limits>

namespace zre {

constexpr float kPi = 3.14159265358979323846f;
constexpr float kDegToRad = kPi / 180.0f;
constexpr float kRadToDeg = 180.0f / kPi;

struct Vec2 {
    float x = 0.0f;
    float y = 0.0f;
};

struct Vec3 {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;

    constexpr Vec3() = default;
    constexpr Vec3(float x_, float y_, float z_) : x(x_), y(y_), z(z_) {}

    Vec3 operator+(const Vec3& o) const { return {x + o.x, y + o.y, z + o.z}; }
    Vec3 operator-(const Vec3& o) const { return {x - o.x, y - o.y, z - o.z}; }
    Vec3 operator-() const { return {-x, -y, -z}; }
    Vec3 operator*(float s) const { return {x * s, y * s, z * s}; }
    Vec3 operator/(float s) const { return {x / s, y / s, z / s}; }
    Vec3& operator+=(const Vec3& o) { x += o.x; y += o.y; z += o.z; return *this; }
    Vec3& operator-=(const Vec3& o) { x -= o.x; y -= o.y; z -= o.z; return *this; }
    Vec3& operator*=(float s) { x *= s; y *= s; z *= s; return *this; }
};

inline Vec3 operator*(float s, const Vec3& v) { return v * s; }

inline float Dot(const Vec3& a, const Vec3& b) {
    return a.x * b.x + a.y * b.y + a.z * b.z;
}

inline Vec3 Cross(const Vec3& a, const Vec3& b) {
    return {
        a.y * b.z - a.z * b.y,
        a.z * b.x - a.x * b.z,
        a.x * b.y - a.y * b.x
    };
}

inline float LengthSq(const Vec3& v) { return Dot(v, v); }
inline float Length(const Vec3& v) { return std::sqrt(LengthSq(v)); }

inline Vec3 Normalize(const Vec3& v) {
    float len = Length(v);
    if (len < 1e-6f) return {0.0f, 0.0f, 0.0f};
    return v / len;
}

inline Vec3 Lerp(const Vec3& a, const Vec3& b, float t) {
    return a + (b - a) * t;
}

struct Vec4 {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;
    float w = 0.0f;
};

struct Quat {
    float x = 0.0f;
    float y = 0.0f;
    float z = 0.0f;
    float w = 1.0f;

    static Quat Identity() { return {0.0f, 0.0f, 0.0f, 1.0f}; }

    static Quat FromEulerDeg(const Vec3& eulerDeg) {
        float rx = eulerDeg.x * kDegToRad * 0.5f;
        float ry = eulerDeg.y * kDegToRad * 0.5f;
        float rz = eulerDeg.z * kDegToRad * 0.5f;
        float cx = std::cos(rx), sx = std::sin(rx);
        float cy = std::cos(ry), sy = std::sin(ry);
        float cz = std::cos(rz), sz = std::sin(rz);
        // Intrinsic Y-X-Z / extrinsic Z-X-Y standard order
        Quat q;
        q.w = cy * cx * cz + sy * sx * sz;
        q.x = cy * sx * cz + sy * cx * sz;
        q.y = sy * cx * cz - cy * sx * sz;
        q.z = cy * cx * sz - sy * sx * cz;
        return q.Normalized();
    }

    Quat Normalized() const {
        float n = std::sqrt(x * x + y * y + z * z + w * w);
        if (n < 1e-6f) return Identity();
        return {x / n, y / n, z / n, w / n};
    }

    Vec3 Rotate(const Vec3& v) const {
        Vec3 qv{x, y, z};
        Vec3 t = Cross(qv, v) * 2.0f;
        return v + t * w + Cross(qv, t);
    }

    Vec3 ToEulerDeg() const {
        Quat q = Normalized();
        // Match Y-X-Z order
        float sinX = 2.0f * (q.w * q.x - q.y * q.z);
        sinX = std::clamp(sinX, -1.0f, 1.0f);
        float rx = std::asin(sinX);
        float ry = 0.0f;
        float rz = 0.0f;
        if (std::abs(sinX) < 0.9999f) {
            ry = std::atan2(2.0f * (q.w * q.y + q.x * q.z), 1.0f - 2.0f * (q.x * q.x + q.y * q.y));
            rz = std::atan2(2.0f * (q.w * q.z + q.x * q.y), 1.0f - 2.0f * (q.x * q.x + q.z * q.z));
        } else {
            ry = std::atan2(-2.0f * (q.x * q.z - q.w * q.y), 1.0f - 2.0f * (q.y * q.y + q.z * q.z));
            rz = 0.0f;
        }
        return {rx * kRadToDeg, ry * kRadToDeg, rz * kRadToDeg};
    }
};

// Column-major 4x4 matrix matching Metal / OpenGL memory layout: m[col * 4 + row]
struct Mat4 {
    float m[16] = {
        1, 0, 0, 0,
        0, 1, 0, 0,
        0, 0, 1, 0,
        0, 0, 0, 1
    };

    static Mat4 Identity() { return Mat4{}; }

    float& At(int col, int row) { return m[col * 4 + row]; }
    float At(int col, int row) const { return m[col * 4 + row]; }

    static Mat4 Translation(const Vec3& t) {
        Mat4 res = Identity();
        res.At(3, 0) = t.x;
        res.At(3, 1) = t.y;
        res.At(3, 2) = t.z;
        return res;
    }

    static Mat4 Scale(const Vec3& s) {
        Mat4 res = Identity();
        res.At(0, 0) = s.x;
        res.At(1, 1) = s.y;
        res.At(2, 2) = s.z;
        return res;
    }

    static Mat4 FromQuat(const Quat& qIn) {
        Quat q = qIn.Normalized();
        float xx = q.x * q.x, yy = q.y * q.y, zz = q.z * q.z;
        float xy = q.x * q.y, xz = q.x * q.z, yz = q.y * q.z;
        float wx = q.w * q.x, wy = q.w * q.y, wz = q.w * q.z;

        Mat4 res = Identity();
        res.At(0, 0) = 1.0f - 2.0f * (yy + zz);
        res.At(0, 1) = 2.0f * (xy + wz);
        res.At(0, 2) = 2.0f * (xz - wy);

        res.At(1, 0) = 2.0f * (xy - wz);
        res.At(1, 1) = 1.0f - 2.0f * (xx + zz);
        res.At(1, 2) = 2.0f * (yz + wx);

        res.At(2, 0) = 2.0f * (xz + wy);
        res.At(2, 1) = 2.0f * (yz - wx);
        res.At(2, 2) = 1.0f - 2.0f * (xx + yy);
        return res;
    }

    static Mat4 TRS(const Vec3& pos, const Vec3& eulerDeg, const Vec3& scl) {
        Mat4 t = Translation(pos);
        Mat4 r = FromQuat(Quat::FromEulerDeg(eulerDeg));
        Mat4 s = Scale(scl);
        return t * r * s;
    }

    // Right-handed perspective with Metal [0, 1] NDC Z range
    static Mat4 PerspectiveMetal(float fovYRad, float aspect, float nearZ, float farZ) {
        float f = 1.0f / std::tan(fovYRad * 0.5f);
        Mat4 res{};
        for (float& v : res.m) v = 0.0f;
        res.At(0, 0) = f / std::max(aspect, 1e-4f);
        res.At(1, 1) = f;
        res.At(2, 2) = farZ / (nearZ - farZ);
        res.At(2, 3) = -1.0f;
        res.At(3, 2) = (nearZ * farZ) / (nearZ - farZ);
        return res;
    }

    static Mat4 LookAtRH(const Vec3& eye, const Vec3& target, const Vec3& up) {
        Vec3 z = Normalize(eye - target);
        Vec3 x = Normalize(Cross(up, z));
        if (LengthSq(x) < 1e-6f) {
            x = Normalize(Cross({0.0f, 0.0f, 1.0f}, z));
        }
        Vec3 y = Cross(z, x);

        Mat4 res = Identity();
        res.At(0, 0) = x.x; res.At(1, 0) = x.y; res.At(2, 0) = x.z; res.At(3, 0) = -Dot(x, eye);
        res.At(0, 1) = y.x; res.At(1, 1) = y.y; res.At(2, 1) = y.z; res.At(3, 1) = -Dot(y, eye);
        res.At(0, 2) = z.x; res.At(1, 2) = z.y; res.At(2, 2) = z.z; res.At(3, 2) = -Dot(z, eye);
        return res;
    }

    Mat4 operator*(const Mat4& b) const {
        Mat4 r{};
        for (int col = 0; col < 4; ++col) {
            for (int row = 0; row < 4; ++row) {
                float sum = 0.0f;
                for (int k = 0; k < 4; ++k) {
                    sum += At(k, row) * b.At(col, k);
                }
                r.At(col, row) = sum;
            }
        }
        return r;
    }

    Vec3 TransformPoint(const Vec3& p) const {
        float x = At(0, 0) * p.x + At(1, 0) * p.y + At(2, 0) * p.z + At(3, 0);
        float y = At(0, 1) * p.x + At(1, 1) * p.y + At(2, 1) * p.z + At(3, 1);
        float z = At(0, 2) * p.x + At(1, 2) * p.y + At(2, 2) * p.z + At(3, 2);
        float w = At(0, 3) * p.x + At(1, 3) * p.y + At(2, 3) * p.z + At(3, 3);
        if (std::abs(w) > 1e-6f && std::abs(w - 1.0f) > 1e-6f) {
            return {x / w, y / w, z / w};
        }
        return {x, y, z};
    }

    Vec3 TransformDirection(const Vec3& d) const {
        return {
            At(0, 0) * d.x + At(1, 0) * d.y + At(2, 0) * d.z,
            At(0, 1) * d.x + At(1, 1) * d.y + At(2, 1) * d.z,
            At(0, 2) * d.x + At(1, 2) * d.y + At(2, 2) * d.z
        };
    }

    bool Inverse(Mat4& out) const {
        const float* a = m;
        float inv[16]{};

        inv[0] = a[5] * a[10] * a[15] - a[5] * a[11] * a[14] - a[9] * a[6] * a[15] +
                 a[9] * a[7] * a[14] + a[13] * a[6] * a[11] - a[13] * a[7] * a[10];
        inv[4] = -a[4] * a[10] * a[15] + a[4] * a[11] * a[14] + a[8] * a[6] * a[15] -
                 a[8] * a[7] * a[14] - a[12] * a[6] * a[11] + a[12] * a[7] * a[10];
        inv[8] = a[4] * a[9] * a[15] - a[4] * a[11] * a[13] - a[8] * a[5] * a[15] +
                 a[8] * a[7] * a[13] + a[12] * a[5] * a[11] - a[12] * a[7] * a[9];
        inv[12] = -a[4] * a[9] * a[14] + a[4] * a[10] * a[13] + a[8] * a[5] * a[14] -
                  a[8] * a[6] * a[13] - a[12] * a[5] * a[10] + a[12] * a[6] * a[9];

        inv[1] = -a[1] * a[10] * a[15] + a[1] * a[11] * a[14] + a[9] * a[2] * a[15] -
                 a[9] * a[3] * a[14] - a[13] * a[2] * a[11] + a[13] * a[3] * a[10];
        inv[5] = a[0] * a[10] * a[15] - a[0] * a[11] * a[14] - a[8] * a[2] * a[15] +
                 a[8] * a[3] * a[14] + a[12] * a[2] * a[11] - a[12] * a[3] * a[10];
        inv[9] = -a[0] * a[9] * a[15] + a[0] * a[11] * a[13] + a[8] * a[1] * a[15] -
                 a[8] * a[3] * a[13] - a[12] * a[1] * a[11] + a[12] * a[3] * a[9];
        inv[13] = a[0] * a[9] * a[14] - a[0] * a[10] * a[13] - a[8] * a[1] * a[14] +
                  a[8] * a[2] * a[13] + a[12] * a[1] * a[10] - a[12] * a[2] * a[9];

        inv[2] = a[1] * a[6] * a[15] - a[1] * a[7] * a[14] - a[5] * a[2] * a[15] +
                 a[5] * a[3] * a[14] + a[13] * a[2] * a[7] - a[13] * a[3] * a[6];
        inv[6] = -a[0] * a[6] * a[15] + a[0] * a[7] * a[14] + a[4] * a[2] * a[15] -
                 a[4] * a[3] * a[14] - a[12] * a[2] * a[7] + a[12] * a[3] * a[6];
        inv[10] = a[0] * a[5] * a[15] - a[0] * a[7] * a[13] - a[4] * a[1] * a[15] +
                  a[4] * a[3] * a[13] + a[12] * a[1] * a[7] - a[12] * a[3] * a[5];
        inv[14] = -a[0] * a[5] * a[14] + a[0] * a[6] * a[13] + a[4] * a[1] * a[14] -
                  a[4] * a[2] * a[13] - a[12] * a[1] * a[6] + a[12] * a[2] * a[5];

        inv[3] = -a[1] * a[6] * a[11] + a[1] * a[7] * a[10] + a[5] * a[2] * a[11] -
                 a[5] * a[3] * a[10] - a[9] * a[2] * a[7] + a[9] * a[3] * a[6];
        inv[7] = a[0] * a[6] * a[11] - a[0] * a[7] * a[10] - a[4] * a[2] * a[11] +
                 a[4] * a[3] * a[10] + a[8] * a[2] * a[7] - a[8] * a[3] * a[6];
        inv[11] = -a[0] * a[5] * a[11] + a[0] * a[7] * a[9] + a[4] * a[1] * a[11] -
                  a[4] * a[3] * a[9] - a[8] * a[1] * a[7] + a[8] * a[3] * a[5];
        inv[15] = a[0] * a[5] * a[10] - a[0] * a[6] * a[9] - a[4] * a[1] * a[10] +
                  a[4] * a[2] * a[9] + a[8] * a[1] * a[6] - a[8] * a[2] * a[5];

        float det = a[0] * inv[0] + a[1] * inv[4] + a[2] * inv[8] + a[3] * inv[12];
        if (std::abs(det) < 1e-8f) return false;
        float invDet = 1.0f / det;
        for (int i = 0; i < 16; ++i) out.m[i] = inv[i] * invDet;
        return true;
    }
};

struct AABB {
    Vec3 min{std::numeric_limits<float>::max(), std::numeric_limits<float>::max(), std::numeric_limits<float>::max()};
    Vec3 max{std::numeric_limits<float>::lowest(), std::numeric_limits<float>::lowest(), std::numeric_limits<float>::lowest()};

    void Expand(const Vec3& p) {
        min.x = std::min(min.x, p.x);
        min.y = std::min(min.y, p.y);
        min.z = std::min(min.z, p.z);
        max.x = std::max(max.x, p.x);
        max.y = std::max(max.y, p.y);
        max.z = std::max(max.z, p.z);
    }

    bool IsValid() const {
        return min.x <= max.x && min.y <= max.y && min.z <= max.z;
    }

    Vec3 Center() const { return (min + max) * 0.5f; }
    Vec3 Extents() const { return (max - min) * 0.5f; }

    AABB Transform(const Mat4& mat) const {
        if (!IsValid()) return *this;
        AABB out;
        for (int ix = 0; ix < 2; ++ix) {
            for (int iy = 0; iy < 2; ++iy) {
                for (int iz = 0; iz < 2; ++iz) {
                    Vec3 corner{
                        ix ? max.x : min.x,
                        iy ? max.y : min.y,
                        iz ? max.z : min.z
                    };
                    out.Expand(mat.TransformPoint(corner));
                }
            }
        }
        return out;
    }
};

struct Ray {
    Vec3 origin;
    Vec3 dir; // normalized
};

inline bool IntersectRayAABB(const Ray& ray, const AABB& box, float& outT) {
    if (!box.IsValid()) return false;
    float tmin = 0.0f;
    float tmax = std::numeric_limits<float>::max();

    const float orig[3] = {ray.origin.x, ray.origin.y, ray.origin.z};
    const float dir[3] = {ray.dir.x, ray.dir.y, ray.dir.z};
    const float bmin[3] = {box.min.x, box.min.y, box.min.z};
    const float bmax[3] = {box.max.x, box.max.y, box.max.z};

    for (int i = 0; i < 3; ++i) {
        if (std::abs(dir[i]) < 1e-6f) {
            if (orig[i] < bmin[i] || orig[i] > bmax[i]) return false;
        } else {
            float invD = 1.0f / dir[i];
            float t1 = (bmin[i] - orig[i]) * invD;
            float t2 = (bmax[i] - orig[i]) * invD;
            if (t1 > t2) std::swap(t1, t2);
            tmin = std::max(tmin, t1);
            tmax = std::min(tmax, t2);
            if (tmin > tmax) return false;
        }
    }
    outT = tmin;
    return true;
}

} // namespace zre
