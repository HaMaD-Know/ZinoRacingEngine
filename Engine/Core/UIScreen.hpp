#pragma once

#include "Core/Json.hpp"

#include <string>
#include <vector>

namespace zre {

struct UIWidget {
    std::string id;
    std::string name;
    std::string type;        // Text, Speedometer, Tachometer, GearIndicator, LapTimer, PositionBadge, DriftScore, ProgressBar, Panel, Button, Minimap
    float x = 0.05f;         // normalized 0..1
    float y = 0.05f;         // normalized 0..1
    float width = 0.18f;     // normalized 0..1
    float height = 0.10f;    // normalized 0..1
    std::string text;
    std::string colorHex = "#F5F7FA";
    std::string bgColorHex = "#141821CC";
    float fontSize = 18.0f;
    bool visible = true;
    std::string dataBinding;   // speedKmh, rpm, gear, lapTime, lapNumber, position, driftScore, countdown
    std::string actionBinding; // none, resetCar, toggleCamera, pauseRace
};

struct UIScreen {
    std::string name = "MainHUD";
    std::string templateName = "Modern GT HUD";
    std::vector<UIWidget> widgets;

    static UIScreen FromTemplate(const std::string& tmplName);
    JsonValue ToJson() const;
    bool FromJson(const JsonValue& j);
};

} // namespace zre
