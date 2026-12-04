#pragma once

#include "Core/Json.hpp"
#include "Core/Math.hpp"
#include "Core/Scene.hpp"

#include <cstdint>
#include <string>
#include <vector>

namespace zre {

enum class EasingType {
    Linear = 0,
    EaseInOut = 1,
    Step = 2
};

struct AnimationKeyframe {
    float timeSec = 0.0f;
    Vec3 position{0.0f, 0.0f, 0.0f};
    Vec3 rotationDeg{0.0f, 0.0f, 0.0f};
    Vec3 scale{1.0f, 1.0f, 1.0f};
    EasingType easing = EasingType::EaseInOut;
};

struct AnimationTrack {
    uint64_t targetEntityId = 0;
    std::string targetName;
    std::vector<AnimationKeyframe> keyframes;
};

struct AnimationClip {
    std::string name = "Start Banner Pulse";
    float durationSec = 4.0f;
    bool loop = true;
    std::vector<AnimationTrack> tracks;

    JsonValue ToJson() const;
    bool FromJson(const JsonValue& j);
};

class AnimationSystem {
public:
    static AnimationClip CreateDefaultClip(const Scene& scene);
    static void EvaluateClip(const AnimationClip& clip, float timeSec, Scene& scene);
    static void AddOrUpdateKeyframe(AnimationClip& clip,
                                    uint64_t entityId,
                                    const std::string& entityName,
                                    float timeSec,
                                    const TransformComponent& tr,
                                    EasingType easing);
};

} // namespace zre
