#include "Core/Animation.hpp"

#include <algorithm>
#include <cmath>

namespace zre {

static const char* EasingToStr(EasingType e) {
    switch (e) {
        case EasingType::Linear: return "linear";
        case EasingType::EaseInOut: return "easeInOut";
        case EasingType::Step: return "step";
    }
    return "easeInOut";
}

static EasingType StrToEasing(const std::string& s) {
    if (s == "linear") return EasingType::Linear;
    if (s == "step") return EasingType::Step;
    return EasingType::EaseInOut;
}

static JsonValue V3Json(const Vec3& v) {
    JsonValue a = JsonValue::MakeArray();
    a.PushBack(v.x); a.PushBack(v.y); a.PushBack(v.z);
    return a;
}

static Vec3 JsonV3(const JsonValue& j, const Vec3& def) {
    const auto& a = j.AsArray();
    if (a.size() < 3) return def;
    return {a[0].AsFloat(def.x), a[1].AsFloat(def.y), a[2].AsFloat(def.z)};
}

JsonValue AnimationClip::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["name"] = name;
    j["durationSec"] = durationSec;
    j["loop"] = loop;
    JsonValue ta = JsonValue::MakeArray();
    for (const auto& t : tracks) {
        JsonValue tj = JsonValue::MakeObject();
        tj["targetEntityId"] = t.targetEntityId;
        tj["targetName"] = t.targetName;
        JsonValue ka = JsonValue::MakeArray();
        for (const auto& k : t.keyframes) {
            JsonValue kj = JsonValue::MakeObject();
            kj["timeSec"] = k.timeSec;
            kj["position"] = V3Json(k.position);
            kj["rotationDeg"] = V3Json(k.rotationDeg);
            kj["scale"] = V3Json(k.scale);
            kj["easing"] = EasingToStr(k.easing);
            ka.PushBack(std::move(kj));
        }
        tj["keyframes"] = std::move(ka);
        ta.PushBack(std::move(tj));
    }
    j["tracks"] = std::move(ta);
    return j;
}

bool AnimationClip::FromJson(const JsonValue& j) {
    if (!j.IsObject()) return false;
    name = j.Get("name").AsString("MainClip");
    durationSec = std::max(j.Get("durationSec").AsFloat(4.0f), 0.1f);
    loop = j.Get("loop").AsBool(true);
    tracks.clear();
    for (const auto& tj : j.Get("tracks").AsArray()) {
        AnimationTrack t;
        t.targetEntityId = tj.Get("targetEntityId").AsUInt64(0);
        t.targetName = tj.Get("targetName").AsString();
        for (const auto& kj : tj.Get("keyframes").AsArray()) {
            AnimationKeyframe k;
            k.timeSec = kj.Get("timeSec").AsFloat(0.0f);
            k.position = JsonV3(kj.Get("position"), {0, 0, 0});
            k.rotationDeg = JsonV3(kj.Get("rotationDeg"), {0, 0, 0});
            k.scale = JsonV3(kj.Get("scale"), {1, 1, 1});
            k.easing = StrToEasing(kj.Get("easing").AsString("easeInOut"));
            t.keyframes.push_back(std::move(k));
        }
        std::sort(t.keyframes.begin(), t.keyframes.end(),
                  [](const AnimationKeyframe& a, const AnimationKeyframe& b) {
                      return a.timeSec < b.timeSec;
                  });
        tracks.push_back(std::move(t));
    }
    return true;
}

AnimationClip AnimationSystem::CreateDefaultClip(const Scene& scene) {
    AnimationClip clip;
    clip.name = "Start Banner Sweep";
    clip.durationSec = 4.0f;
    clip.loop = true;

    for (const auto& e : scene.GetEntities()) {
        if (e.name == "Start Banner") {
            AnimationTrack tr;
            tr.targetEntityId = e.id;
            tr.targetName = e.name;
            tr.keyframes = {
                {0.0f, e.transform.position, e.transform.rotationDeg, e.transform.scale, EasingType::EaseInOut},
                {2.0f, {e.transform.position.x, e.transform.position.y + 0.45f, e.transform.position.z}, e.transform.rotationDeg, e.transform.scale, EasingType::EaseInOut},
                {4.0f, e.transform.position, e.transform.rotationDeg, e.transform.scale, EasingType::EaseInOut}
            };
            clip.tracks.push_back(std::move(tr));
            break;
        }
    }
    return clip;
}

void AnimationSystem::EvaluateClip(const AnimationClip& clip, float timeSec, Scene& scene) {
    if (clip.durationSec <= 0.0f) return;
    float evalTime = clip.loop
        ? std::fmod(std::fmod(timeSec, clip.durationSec) + clip.durationSec, clip.durationSec)
        : std::clamp(timeSec, 0.0f, clip.durationSec);

    for (const auto& tr : clip.tracks) {
        if (tr.keyframes.empty()) continue;
        Entity* ent = scene.FindEntity(tr.targetEntityId);
        if (!ent && !tr.targetName.empty()) {
            for (auto& candidate : scene.GetEntitiesMut()) {
                if (candidate.name == tr.targetName) {
                    ent = &candidate;
                    break;
                }
            }
        }
        if (!ent) continue;

        if (tr.keyframes.size() == 1 || evalTime <= tr.keyframes.front().timeSec) {
            const auto& k = tr.keyframes.front();
            ent->transform.position = k.position;
            ent->transform.rotationDeg = k.rotationDeg;
            ent->transform.scale = k.scale;
            continue;
        }
        if (evalTime >= tr.keyframes.back().timeSec) {
            const auto& k = tr.keyframes.back();
            ent->transform.position = k.position;
            ent->transform.rotationDeg = k.rotationDeg;
            ent->transform.scale = k.scale;
            continue;
        }

        for (size_t i = 0; i + 1 < tr.keyframes.size(); ++i) {
            const auto& k0 = tr.keyframes[i];
            const auto& k1 = tr.keyframes[i + 1];
            if (evalTime >= k0.timeSec && evalTime <= k1.timeSec) {
                float span = std::max(k1.timeSec - k0.timeSec, 1e-4f);
                float u = std::clamp((evalTime - k0.timeSec) / span, 0.0f, 1.0f);
                float t = u;
                if (k0.easing == EasingType::Step) {
                    t = 0.0f;
                } else if (k0.easing == EasingType::EaseInOut) {
                    t = u * u * (3.0f - 2.0f * u);
                }
                ent->transform.position = Lerp(k0.position, k1.position, t);
                ent->transform.rotationDeg = Lerp(k0.rotationDeg, k1.rotationDeg, t);
                ent->transform.scale = Lerp(k0.scale, k1.scale, t);
                break;
            }
        }
    }
}

void AnimationSystem::AddOrUpdateKeyframe(AnimationClip& clip,
                                          uint64_t entityId,
                                          const std::string& entityName,
                                          float timeSec,
                                          const TransformComponent& tr,
                                          EasingType easing) {
    float t = std::clamp(timeSec, 0.0f, std::max(clip.durationSec, 0.1f));
    AnimationTrack* found = nullptr;
    for (auto& track : clip.tracks) {
        if (track.targetEntityId == entityId) {
            found = &track;
            break;
        }
    }
    if (!found) {
        clip.tracks.push_back(AnimationTrack{entityId, entityName, {}});
        found = &clip.tracks.back();
    }

    AnimationKeyframe kf{t, tr.position, tr.rotationDeg, tr.scale, easing};
    for (auto& existing : found->keyframes) {
        if (std::abs(existing.timeSec - t) < 0.05f) {
            existing = kf;
            return;
        }
    }
    found->keyframes.push_back(kf);
    std::sort(found->keyframes.begin(), found->keyframes.end(),
              [](const AnimationKeyframe& a, const AnimationKeyframe& b) {
                  return a.timeSec < b.timeSec;
              });
}

} // namespace zre
