#include "Core/GltfLoader.hpp"
#include "Core/Json.hpp"
#include "Core/PathUtil.hpp"

#include <cstring>
#include <filesystem>
#include <fstream>

namespace zre {

namespace fs = std::filesystem;

static uint32_t ReadU32LE(const uint8_t* p) {
    return static_cast<uint32_t>(p[0]) |
           (static_cast<uint32_t>(p[1]) << 8) |
           (static_cast<uint32_t>(p[2]) << 16) |
           (static_cast<uint32_t>(p[3]) << 24);
}

static uint16_t ReadU16LE(const uint8_t* p) {
    return static_cast<uint16_t>(p[0]) | (static_cast<uint16_t>(p[1]) << 8);
}

static float ReadF32LE(const uint8_t* p) {
    uint32_t u = ReadU32LE(p);
    float f = 0.0f;
    std::memcpy(&f, &u, sizeof(float));
    return f;
}

static bool ReadFileBytes(const std::string& path, std::vector<uint8_t>& out, std::string& err) {
    std::ifstream ifs(PathFromUtf8(path), std::ios::binary | std::ios::ate);
    if (!ifs) {
        err = "Unable to open file: " + path;
        return false;
    }
    auto sz = ifs.tellg();
    if (sz < 0) {
        err = "Failed to determine file size: " + path;
        return false;
    }
    out.resize(static_cast<size_t>(sz));
    ifs.seekg(0, std::ios::beg);
    if (sz > 0 && !ifs.read(reinterpret_cast<char*>(out.data()), sz)) {
        err = "Failed to read file bytes: " + path;
        return false;
    }
    return true;
}

static bool DecodeBase64(const std::string& in, std::vector<uint8_t>& out) {
    static const int T[256] = {
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,62,-1,-1,-1,63,
        52,53,54,55,56,57,58,59,60,61,-1,-1,-1,-1,-1,-1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9,10,11,12,13,14,
        15,16,17,18,19,20,21,22,23,24,25,-1,-1,-1,-1,-1,
        -1,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,
        41,42,43,44,45,46,47,48,49,50,51,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,
        -1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1,-1
    };
    out.clear();
    int val = 0, valb = -8;
    for (unsigned char c : in) {
        if (T[c] == -1) continue;
        val = (val << 6) + T[c];
        valb += 6;
        if (valb >= 0) {
            out.push_back(static_cast<uint8_t>((val >> valb) & 0xFF));
            valb -= 8;
        }
    }
    return true;
}

static size_t AccessorTypeComponents(const std::string& t) {
    if (t == "SCALAR") return 1;
    if (t == "VEC2") return 2;
    if (t == "VEC3") return 3;
    if (t == "VEC4") return 4;
    if (t == "MAT2") return 4;
    if (t == "MAT3") return 9;
    if (t == "MAT4") return 16;
    return 0;
}

static size_t ComponentByteSize(int componentType) {
    switch (componentType) {
        case 5120: // BYTE
        case 5121: // UNSIGNED_BYTE
            return 1;
        case 5122: // SHORT
        case 5123: // UNSIGNED_SHORT
            return 2;
        case 5125: // UNSIGNED_INT
        case 5126: // FLOAT
            return 4;
        default:
            return 0;
    }
}

static bool ParseGltfDocument(const JsonValue& root,
                              const std::vector<std::vector<uint8_t>>& buffers,
                              const std::string& debugName,
                              GltfLoadResult& res) {
    const auto& accessors = root.Get("accessors").AsArray();
    const auto& bufferViews = root.Get("bufferViews").AsArray();
    const auto& meshes = root.Get("meshes").AsArray();
    const auto& materials = root.Get("materials").AsArray();
    const auto& textures = root.Get("textures").AsArray();
    const auto& images = root.Get("images").AsArray();

    if (meshes.empty()) {
        res.error = "glTF contains no meshes";
        return false;
    }

    auto readAccessorInfo = [&](int accessorIdx, const uint8_t*& basePtr, size_t& stride,
                                size_t& count, int& componentType, size_t& numComp) -> bool {
        if (accessorIdx < 0 || static_cast<size_t>(accessorIdx) >= accessors.size()) return false;
        const auto& acc = accessors[accessorIdx];
        int bvIdx = acc.Get("bufferView").AsInt(-1);
        if (bvIdx < 0 || static_cast<size_t>(bvIdx) >= bufferViews.size()) return false;
        const auto& bv = bufferViews[bvIdx];
        int bufIdx = bv.Get("buffer").AsInt(0);
        if (bufIdx < 0 || static_cast<size_t>(bufIdx) >= buffers.size()) return false;

        const auto& buf = buffers[bufIdx];
        size_t bvOffset = static_cast<size_t>(bv.Get("byteOffset").AsUInt64(0));
        size_t accOffset = static_cast<size_t>(acc.Get("byteOffset").AsUInt64(0));
        count = static_cast<size_t>(acc.Get("count").AsUInt64(0));
        componentType = acc.Get("componentType").AsInt(0);
        numComp = AccessorTypeComponents(acc.Get("type").AsString());
        size_t elemSize = ComponentByteSize(componentType) * numComp;
        if (elemSize == 0 || count == 0) return false;

        stride = static_cast<size_t>(bv.Get("byteStride").AsUInt64(0));
        if (stride == 0) stride = elemSize;

        size_t totalOffset = bvOffset + accOffset;
        if (totalOffset + (count - 1) * stride + elemSize > buf.size()) return false;
        basePtr = buf.data() + totalOffset;
        return true;
    };

    auto appendMesh = [&](int meshIdx, const Mat4& xform) {
        if (meshIdx < 0 || static_cast<size_t>(meshIdx) >= meshes.size()) return;
        const auto& meshJson = meshes[meshIdx];
        const auto& primitives = meshJson.Get("primitives").AsArray();

        for (const auto& prim : primitives) {
            int mode = prim.Get("mode").AsInt(4);
            if (mode != 4) {
                res.warnings.push_back("Skipped non-triangle primitive (mode=" + std::to_string(mode) + ")");
                continue;
            }
            const auto& attrs = prim.Get("attributes");
            if (!attrs.Has("POSITION")) {
                res.warnings.push_back("Skipped primitive missing POSITION attribute");
                continue;
            }

            const uint8_t* posPtr = nullptr;
            size_t posStride = 0, posCount = 0, posComp = 0;
            int posType = 0;
            if (!readAccessorInfo(attrs.Get("POSITION").AsInt(-1), posPtr, posStride, posCount, posType, posComp) ||
                posType != 5126 || posComp != 3) {
                res.warnings.push_back("Unsupported POSITION accessor format");
                continue;
            }

            const uint8_t* normPtr = nullptr;
            size_t normStride = 0, normCount = 0, normComp = 0;
            int normType = 0;
            bool hasNorm = attrs.Has("NORMAL") &&
                           readAccessorInfo(attrs.Get("NORMAL").AsInt(-1), normPtr, normStride, normCount, normType, normComp) &&
                           normType == 5126 && normComp == 3 && normCount == posCount;

            const uint8_t* uvPtr = nullptr;
            size_t uvStride = 0, uvCount = 0, uvComp = 0;
            int uvType = 0;
            bool hasUV = attrs.Has("TEXCOORD_0") &&
                         readAccessorInfo(attrs.Get("TEXCOORD_0").AsInt(-1), uvPtr, uvStride, uvCount, uvType, uvComp) &&
                         uvType == 5126 && uvComp == 2 && uvCount == posCount;

            Vec4 baseColor{1, 1, 1, 1};
            int matIdx = prim.Get("material").AsInt(-1);
            if (matIdx >= 0 && static_cast<size_t>(matIdx) < materials.size()) {
                const auto& pbr = materials[matIdx].Get("pbrMetallicRoughness");
                const auto& bcf = pbr.Get("baseColorFactor").AsArray();
                if (bcf.size() >= 4) {
                    baseColor.x = bcf[0].AsFloat(1.0f);
                    baseColor.y = bcf[1].AsFloat(1.0f);
                    baseColor.z = bcf[2].AsFloat(1.0f);
                    baseColor.w = bcf[3].AsFloat(1.0f);
                }
                if (res.mesh.embeddedBaseColorImage.empty() && pbr.Has("baseColorTexture")) {
                    int texIdx = pbr.Get("baseColorTexture").Get("index").AsInt(-1);
                    if (texIdx >= 0 && static_cast<size_t>(texIdx) < textures.size()) {
                        int imgIdx = textures[texIdx].Get("source").AsInt(-1);
                        if (imgIdx >= 0 && static_cast<size_t>(imgIdx) < images.size()) {
                            const auto& img = images[imgIdx];
                            res.mesh.embeddedBaseColorMime = img.Get("mimeType").AsString("image/png");
                            if (img.Has("bufferView")) {
                                int bvIdx = img.Get("bufferView").AsInt(-1);
                                if (bvIdx >= 0 && static_cast<size_t>(bvIdx) < bufferViews.size()) {
                                    const auto& bv = bufferViews[bvIdx];
                                    int bufIdx = bv.Get("buffer").AsInt(0);
                                    size_t off = static_cast<size_t>(bv.Get("byteOffset").AsUInt64(0));
                                    size_t len = static_cast<size_t>(bv.Get("byteLength").AsUInt64(0));
                                    if (bufIdx >= 0 && static_cast<size_t>(bufIdx) < buffers.size() &&
                                        len > 0 && off + len <= buffers[bufIdx].size()) {
                                        res.mesh.embeddedBaseColorImage.assign(
                                            buffers[bufIdx].begin() + off,
                                            buffers[bufIdx].begin() + off + len);
                                    }
                                }
                            } else if (img.Has("uri")) {
                                std::string uri = img.Get("uri").AsString();
                                if (uri.rfind("data:", 0) == 0) {
                                    auto comma = uri.find(',');
                                    if (comma != std::string::npos) {
                                        DecodeBase64(uri.substr(comma + 1), res.mesh.embeddedBaseColorImage);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            uint32_t vertexBase = static_cast<uint32_t>(res.mesh.vertices.size());
            for (size_t i = 0; i < posCount; ++i) {
                const float* p = nullptr;
                Vec3 pos{
                    ReadF32LE(posPtr + i * posStride + 0),
                    ReadF32LE(posPtr + i * posStride + 4),
                    ReadF32LE(posPtr + i * posStride + 8)
                };
                pos = xform.TransformPoint(pos);

                Vec3 n{0.0f, 0.0f, 0.0f};
                if (hasNorm) {
                    n = Normalize(xform.TransformDirection({
                        ReadF32LE(normPtr + i * normStride + 0),
                        ReadF32LE(normPtr + i * normStride + 4),
                        ReadF32LE(normPtr + i * normStride + 8)
                    }));
                }

                float u = 0.0f, v = 0.0f;
                if (hasUV) {
                    u = ReadF32LE(uvPtr + i * uvStride + 0);
                    v = ReadF32LE(uvPtr + i * uvStride + 4);
                }
                (void)p;
                res.mesh.vertices.push_back(Vertex{
                    {pos.x, pos.y, pos.z},
                    {n.x, n.y, n.z},
                    {u, v},
                    {baseColor.x, baseColor.y, baseColor.z, baseColor.w}
                });
            }

            if (prim.Has("indices")) {
                const uint8_t* idxPtr = nullptr;
                size_t idxStride = 0, idxCount = 0, idxComp = 0;
                int idxType = 0;
                if (readAccessorInfo(prim.Get("indices").AsInt(-1), idxPtr, idxStride, idxCount, idxType, idxComp) &&
                    idxComp == 1) {
                    for (size_t i = 0; i < idxCount; ++i) {
                        uint32_t idx = 0;
                        const uint8_t* elem = idxPtr + i * idxStride;
                        if (idxType == 5123) idx = ReadU16LE(elem);
                        else if (idxType == 5125) idx = ReadU32LE(elem);
                        else if (idxType == 5121) idx = elem[0];
                        if (idx < posCount) {
                            res.mesh.indices.push_back(vertexBase + idx);
                        }
                    }
                }
            } else {
                for (uint32_t i = 0; i < static_cast<uint32_t>(posCount); ++i) {
                    res.mesh.indices.push_back(vertexBase + i);
                }
            }
        }
    };

    const auto& nodes = root.Get("nodes").AsArray();
    const auto& scenes = root.Get("scenes").AsArray();
    if (!nodes.empty() && !scenes.empty()) {
        int sceneIdx = root.Get("scene").AsInt(0);
        if (sceneIdx < 0 || static_cast<size_t>(sceneIdx) >= scenes.size()) sceneIdx = 0;

        auto traverseNode = [&](auto& self, int nodeIdx, const Mat4& parentM) -> void {
            if (nodeIdx < 0 || static_cast<size_t>(nodeIdx) >= nodes.size()) return;
            const auto& node = nodes[nodeIdx];
            Mat4 local = Mat4::Identity();
            if (node.Has("matrix")) {
                const auto& ma = node.Get("matrix").AsArray();
                if (ma.size() == 16) {
                    for (int i = 0; i < 16; ++i) local.m[i] = ma[i].AsFloat(0.0f);
                }
            } else {
                Vec3 t{0, 0, 0};
                if (node.Has("translation")) {
                    const auto& ta = node.Get("translation").AsArray();
                    if (ta.size() >= 3) t = {ta[0].AsFloat(), ta[1].AsFloat(), ta[2].AsFloat()};
                }
                Quat q = Quat::Identity();
                if (node.Has("rotation")) {
                    const auto& ra = node.Get("rotation").AsArray();
                    if (ra.size() >= 4) q = {ra[0].AsFloat(), ra[1].AsFloat(), ra[2].AsFloat(), ra[3].AsFloat(1.0f)};
                }
                Vec3 s{1, 1, 1};
                if (node.Has("scale")) {
                    const auto& sa = node.Get("scale").AsArray();
                    if (sa.size() >= 3) s = {sa[0].AsFloat(1.0f), sa[1].AsFloat(1.0f), sa[2].AsFloat(1.0f)};
                }
                local = Mat4::Translation(t) * Mat4::FromQuat(q) * Mat4::Scale(s);
            }
            Mat4 world = parentM * local;
            if (node.Has("mesh")) {
                appendMesh(node.Get("mesh").AsInt(-1), world);
            }
            for (const auto& ch : node.Get("children").AsArray()) {
                self(self, ch.AsInt(-1), world);
            }
        };

        for (const auto& rn : scenes[sceneIdx].Get("nodes").AsArray()) {
            traverseNode(traverseNode, rn.AsInt(-1), Mat4::Identity());
        }
    } else {
        for (size_t i = 0; i < meshes.size(); ++i) {
            appendMesh(static_cast<int>(i), Mat4::Identity());
        }
    }

    if (res.mesh.vertices.empty() || res.mesh.indices.empty()) {
        res.error = "No valid triangle geometry found in glTF file";
        return false;
    }

    res.mesh.name = debugName;
    res.mesh.RecalculateFlatNormalsIfZero();
    res.mesh.RecalculateBounds();
    res.success = true;
    return true;
}

GltfLoadResult GltfLoader::LoadFromGlbBytes(const uint8_t* data, size_t size, const std::string& debugName) {
    GltfLoadResult res;
    if (!data || size < 12) {
        res.error = "File too small to be a valid GLB";
        return res;
    }

    uint32_t magic = ReadU32LE(data);
    uint32_t version = ReadU32LE(data + 4);
    uint32_t length = ReadU32LE(data + 8);
    if (magic != 0x46546C67u) { // 'glTF'
        res.error = "Invalid GLB magic header (file is not binary glTF 2.0)";
        return res;
    }
    if (version != 2) {
        res.error = "Unsupported GLB version: " + std::to_string(version);
        return res;
    }
    if (length > size) {
        res.error = "Truncated GLB container";
        return res;
    }

    std::string jsonChunk;
    std::vector<uint8_t> binChunk;
    size_t offset = 12;
    while (offset + 8 <= length) {
        uint32_t chunkLen = ReadU32LE(data + offset);
        uint32_t chunkType = ReadU32LE(data + offset + 4);
        offset += 8;
        if (offset + chunkLen > length) {
            res.error = "Corrupt GLB chunk exceeds file length";
            return res;
        }
        if (chunkType == 0x4E4F534Au) { // 'JSON'
            jsonChunk.assign(reinterpret_cast<const char*>(data + offset), chunkLen);
        } else if (chunkType == 0x004E4942u) { // 'BIN\0'
            binChunk.assign(data + offset, data + offset + chunkLen);
        }
        offset += chunkLen;
    }

    if (jsonChunk.empty()) {
        res.error = "GLB missing JSON chunk";
        return res;
    }

    JsonValue root;
    std::string parseErr;
    if (!JsonValue::Parse(jsonChunk, root, &parseErr)) {
        res.error = "Failed to parse GLB JSON chunk: " + parseErr;
        return res;
    }

    std::vector<std::vector<uint8_t>> buffers;
    if (!binChunk.empty()) {
        buffers.push_back(std::move(binChunk));
    }

    ParseGltfDocument(root, buffers, debugName, res);
    return res;
}

GltfLoadResult GltfLoader::LoadFromGltfJson(const std::string& jsonText, const std::string& baseDir, const std::string& debugName) {
    GltfLoadResult res;
    JsonValue root;
    std::string parseErr;
    if (!JsonValue::Parse(jsonText, root, &parseErr)) {
        res.error = "Invalid glTF JSON: " + parseErr;
        return res;
    }
    if (!root.Has("asset") || root.Get("asset").Get("version").AsString().empty()) {
        res.error = "Missing glTF asset.version header";
        return res;
    }

    std::vector<std::vector<uint8_t>> buffers;
    for (const auto& bufJson : root.Get("buffers").AsArray()) {
        std::string uri = bufJson.Get("uri").AsString();
        std::vector<uint8_t> bytes;
        if (uri.rfind("data:", 0) == 0) {
            auto comma = uri.find(',');
            if (comma != std::string::npos) {
                DecodeBase64(uri.substr(comma + 1), bytes);
            }
        } else if (!uri.empty()) {
            fs::path p = PathFromUtf8(baseDir) / PathFromUtf8(uri);
            std::string readErr;
            if (!ReadFileBytes(PathToUtf8(p), bytes, readErr)) {
                res.warnings.push_back("External buffer not found: " + uri);
            }
        }
        buffers.push_back(std::move(bytes));
    }

    ParseGltfDocument(root, buffers, debugName, res);
    return res;
}

GltfLoadResult GltfLoader::LoadFromFile(const std::string& filePath) {
    GltfLoadResult res;
    std::vector<uint8_t> bytes;
    std::string readErr;
    if (!ReadFileBytes(filePath, bytes, readErr)) {
        res.error = readErr;
        return res;
    }

    fs::path p = PathFromUtf8(filePath);
    std::string name = PathToUtf8(p.stem());
    if (bytes.size() >= 4 && ReadU32LE(bytes.data()) == 0x46546C67u) {
        return LoadFromGlbBytes(bytes.data(), bytes.size(), name);
    }

    // Check if JSON glTF
    std::string text(bytes.begin(), bytes.end());
    size_t firstNonWs = text.find_first_not_of(" \t\r\n");
    if (firstNonWs != std::string::npos && text[firstNonWs] == '{') {
        return LoadFromGltfJson(text, PathToUtf8(p.parent_path()), name);
    }

    res.error = "Unrecognized 3D asset signature (expected binary .glb or JSON .gltf)";
    return res;
}

} // namespace zre
