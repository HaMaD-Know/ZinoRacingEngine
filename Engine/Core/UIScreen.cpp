#include "Core/UIScreen.hpp"

namespace zre {

UIScreen UIScreen::FromTemplate(const std::string& tmplName) {
    UIScreen s;
    s.templateName = tmplName;
    s.name = "MainHUD";

    if (tmplName == "Minimalist Sim HUD") {
        s.widgets = {
            {"w_pos", "Position", "PositionBadge", 0.03f, 0.04f, 0.11f, 0.09f, "1 / 4", "#F5A623", "#0F1218D0", 22, true, "position", "none"},
            {"w_lap", "Lap Timer", "LapTimer", 0.38f, 0.04f, 0.24f, 0.09f, "LAP 1/3", "#F5F7FA", "#0F1218D0", 17, true, "lapTime", "none"},
            {"w_spd", "Speedometer", "Speedometer", 0.80f, 0.04f, 0.17f, 0.11f, "0 KM/H", "#FFFFFF", "#0F1218D0", 26, true, "speedKmh", "none"},
            {"w_gear", "Gear", "GearIndicator", 0.72f, 0.04f, 0.07f, 0.11f, "1", "#33B8F0", "#0F1218D0", 26, true, "gear", "none"}
        };
    } else if (tmplName == "Drift HUD") {
        s.widgets = {
            {"w_drift", "Drift Score", "DriftScore", 0.36f, 0.04f, 0.28f, 0.11f, "DRIFT 0", "#F5A623", "#12151CE0", 24, true, "driftScore", "none"},
            {"w_spd", "Speed", "Speedometer", 0.03f, 0.04f, 0.16f, 0.11f, "0 KM/H", "#FFFFFF", "#12151CD8", 24, true, "speedKmh", "none"},
            {"w_rpm", "RPM Bar", "Tachometer", 0.03f, 0.17f, 0.22f, 0.07f, "RPM", "#E52A36", "#12151CD8", 13, true, "rpm", "none"},
            {"w_cam", "Camera Btn", "Button", 0.84f, 0.04f, 0.13f, 0.07f, "CAM", "#33B8F0", "#1A202CE0", 14, true, "", "toggleCamera"}
        };
    } else if (tmplName == "Drag Strip HUD") {
        s.widgets = {
            {"w_title", "Drag Banner", "Text", 0.35f, 0.04f, 0.30f, 0.07f, "1/4 MILE DRAG", "#E52A36", "#10131AD8", 18, true, "", "none"},
            {"w_spd", "Trap Speed", "Speedometer", 0.03f, 0.04f, 0.18f, 0.11f, "0 KM/H", "#FFFFFF", "#10131AD8", 26, true, "speedKmh", "none"},
            {"w_gear", "Gear", "GearIndicator", 0.22f, 0.04f, 0.08f, 0.11f, "1", "#F5A623", "#10131AD8", 26, true, "gear", "none"},
            {"w_rpm", "Tachometer", "Tachometer", 0.03f, 0.17f, 0.27f, 0.07f, "RPM", "#33C76B", "#10131AD8", 13, true, "rpm", "none"},
            {"w_lap", "Elapsed", "LapTimer", 0.74f, 0.04f, 0.23f, 0.10f, "00:00.00", "#33B8F0", "#10131AD8", 18, true, "lapTime", "none"}
        };
    } else {
        // Modern GT HUD
        s.templateName = "Modern GT HUD";
        s.widgets = {
            {"w_pos", "Position Badge", "PositionBadge", 0.025f, 0.04f, 0.13f, 0.11f, "POS 1/4", "#F5A623", "#12161FD8", 22, true, "position", "none"},
            {"w_lap", "Lap & Time", "LapTimer", 0.17f, 0.04f, 0.24f, 0.11f, "LAP 1/3", "#F5F7FA", "#12161FD8", 16, true, "lapTime", "none"},
            {"w_map", "Track Minimap", "Minimap", 0.82f, 0.04f, 0.155f, 0.20f, "MAP", "#33B8F0", "#10141CD8", 12, true, "minimap", "none"},
            {"w_spd", "Speedometer", "Speedometer", 0.43f, 0.04f, 0.16f, 0.11f, "0 KM/H", "#FFFFFF", "#12161FD8", 26, true, "speedKmh", "none"},
            {"w_gear", "Gear", "GearIndicator", 0.60f, 0.04f, 0.07f, 0.11f, "1", "#E52A36", "#12161FD8", 26, true, "gear", "none"},
            {"w_rpm", "Tachometer", "Tachometer", 0.43f, 0.16f, 0.24f, 0.055f, "RPM", "#33B8F0", "#12161FD8", 12, true, "rpm", "none"},
            {"w_cam", "Camera Switch", "Button", 0.69f, 0.04f, 0.11f, 0.07f, "CAMERA", "#33B8F0", "#1A212EE0", 13, true, "", "toggleCamera"},
            {"w_rst", "Reset Car", "Button", 0.69f, 0.12f, 0.11f, 0.07f, "RESET", "#F5A623", "#1A212EE0", 13, true, "", "resetCar"}
        };
    }
    return s;
}

JsonValue UIScreen::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["name"] = name;
    j["templateName"] = templateName;
    JsonValue arr = JsonValue::MakeArray();
    for (const auto& w : widgets) {
        JsonValue wj = JsonValue::MakeObject();
        wj["id"] = w.id;
        wj["name"] = w.name;
        wj["type"] = w.type;
        wj["x"] = w.x;
        wj["y"] = w.y;
        wj["width"] = w.width;
        wj["height"] = w.height;
        wj["text"] = w.text;
        wj["colorHex"] = w.colorHex;
        wj["bgColorHex"] = w.bgColorHex;
        wj["fontSize"] = w.fontSize;
        wj["visible"] = w.visible;
        wj["dataBinding"] = w.dataBinding;
        wj["actionBinding"] = w.actionBinding;
        arr.PushBack(std::move(wj));
    }
    j["widgets"] = std::move(arr);
    return j;
}

bool UIScreen::FromJson(const JsonValue& j) {
    if (!j.IsObject()) return false;
    name = j.Get("name").AsString("MainHUD");
    templateName = j.Get("templateName").AsString("Modern GT HUD");
    widgets.clear();
    for (const auto& wj : j.Get("widgets").AsArray()) {
        UIWidget w;
        w.id = wj.Get("id").AsString();
        w.name = wj.Get("name").AsString("Widget");
        w.type = wj.Get("type").AsString("Text");
        w.x = wj.Get("x").AsFloat(0.05f);
        w.y = wj.Get("y").AsFloat(0.05f);
        w.width = wj.Get("width").AsFloat(0.15f);
        w.height = wj.Get("height").AsFloat(0.10f);
        w.text = wj.Get("text").AsString();
        w.colorHex = wj.Get("colorHex").AsString("#FFFFFF");
        w.bgColorHex = wj.Get("bgColorHex").AsString("#141821CC");
        w.fontSize = wj.Get("fontSize").AsFloat(16.0f);
        w.visible = wj.Get("visible").AsBool(true);
        w.dataBinding = wj.Get("dataBinding").AsString();
        w.actionBinding = wj.Get("actionBinding").AsString("none");
        widgets.push_back(std::move(w));
    }
    return true;
}

} // namespace zre
