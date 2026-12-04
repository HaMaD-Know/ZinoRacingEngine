#include "Core/BlockVM.hpp"

#include <algorithm>
#include <cstdlib>
#include <set>
#include <sstream>

namespace zre {

std::string BlockValidationResult::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["valid"] = valid;
    JsonValue e = JsonValue::MakeArray();
    for (const auto& s : errors) e.PushBack(s);
    j["errors"] = std::move(e);
    JsonValue w = JsonValue::MakeArray();
    for (const auto& s : warnings) w.PushBack(s);
    j["warnings"] = std::move(w);
    return j.Dump(0);
}

static bool IsKnownBlockKind(const std::string& kind) {
    static const std::set<std::string> kKnown = {
        "OnRaceStart", "OnCheckpoint", "OnLapComplete", "OnRaceFinish", "OnSpeedAbove",
        "CompareVar", "IncrementVar", "SetVar",
        "PlayAudio", "ShowToast", "BoostVehicle", "SetWeather", "SetTimeOfDay"
    };
    return kKnown.count(kind) > 0;
}

static bool IsEventKind(const std::string& kind) {
    return kind == "OnRaceStart" || kind == "OnCheckpoint" ||
           kind == "OnLapComplete" || kind == "OnRaceFinish" || kind == "OnSpeedAbove";
}

BlockGraph BlockGraph::FromRecipe(const std::string& recipeName) {
    BlockGraph g;
    g.schemaVersion = 1;
    g.name = recipeName;

    if (recipeName == "High-Speed Boost") {
        g.variables = {
            {"boostCount", "number", "0"}
        };
        g.nodes = {
            {"n1", "OnSpeedAbove", "Events", "When Speed > 130 km/h", 40, 60, {{"threshold", "130"}}},
            {"n2", "BoostVehicle", "Vehicles", "Apply +20% Nitro Boost", 300, 60, {{"factor", "1.20"}}},
            {"n3", "IncrementVar", "Variables", "boostCount += 1", 560, 60, {{"var", "boostCount"}, {"amount", "1"}}},
            {"n4", "ShowToast", "UI", "Show 'NITRO ACTIVE!'", 820, 60, {{"message", "NITRO ACTIVE!"}}}
        };
        g.connections = {
            {"c1", "n1", "exec", "n2"},
            {"c2", "n2", "exec", "n3"},
            {"c3", "n3", "exec", "n4"}
        };
    } else if (recipeName == "Dynamic Weather Finale") {
        g.variables = {
            {"lapsDone", "number", "0"}
        };
        g.nodes = {
            {"n1", "OnLapComplete", "Events", "When Lap Completed", 40, 60, {}},
            {"n2", "IncrementVar", "Variables", "lapsDone += 1", 300, 60, {{"var", "lapsDone"}, {"amount", "1"}}},
            {"n3", "CompareVar", "Logic", "If lapsDone >= 2", 560, 60, {{"var", "lapsDone"}, {"op", ">="}, {"rhs", "2"}}},
            {"n4", "SetWeather", "Environment", "Set Weather: Rain", 820, 40, {{"weather", "Rain"}}},
            {"n5", "ShowToast", "UI", "Show 'RAIN APPROACHING!'", 1080, 40, {{"message", "RAIN APPROACHING!"}}}
        };
        g.connections = {
            {"c1", "n1", "exec", "n2"},
            {"c2", "n2", "exec", "n3"},
            {"c3", "n3", "true", "n4"},
            {"c4", "n4", "exec", "n5"}
        };
    } else {
        // Default: Lap Bonus & Chime
        g.name = "Lap Bonus & Chime";
        g.variables = {
            {"score", "number", "0"},
            {"checkpoints", "number", "0"}
        };
        g.nodes = {
            {"n1", "OnRaceStart", "Events", "When Race Starts", 40, 50, {}},
            {"n2", "ShowToast", "UI", "Show 'LIGHTS OUT — GO!'", 300, 50, {{"message", "LIGHTS OUT — GO!"}}},
            {"n3", "OnCheckpoint", "Events", "When Checkpoint Reached", 40, 190, {}},
            {"n4", "IncrementVar", "Variables", "checkpoints += 1", 300, 190, {{"var", "checkpoints"}, {"amount", "1"}}},
            {"n5", "PlayAudio", "Audio", "Play Checkpoint Ping", 560, 190, {{"cue", "checkpoint_ping"}}},
            {"n6", "OnLapComplete", "Events", "When Lap Completed", 40, 330, {}},
            {"n7", "IncrementVar", "Variables", "score += 100", 300, 330, {{"var", "score"}, {"amount", "100"}}},
            {"n8", "PlayAudio", "Audio", "Play Lap Chime", 560, 330, {{"cue", "lap_chime"}}},
            {"n9", "OnRaceFinish", "Events", "When Race Finishes", 40, 470, {}},
            {"n10", "PlayAudio", "Audio", "Play Finish Fanfare", 300, 470, {{"cue", "finish_fanfare"}}}
        };
        g.connections = {
            {"c1", "n1", "exec", "n2"},
            {"c2", "n3", "exec", "n4"},
            {"c3", "n4", "exec", "n5"},
            {"c4", "n6", "exec", "n7"},
            {"c5", "n7", "exec", "n8"},
            {"c6", "n9", "exec", "n10"}
        };
    }
    return g;
}

BlockValidationResult BlockGraph::Validate() const {
    BlockValidationResult res;
    std::set<std::string> nodeIds;
    std::set<std::string> hasIncoming;

    for (const auto& n : nodes) {
        if (!nodeIds.insert(n.id).second) {
            res.valid = false;
            res.errors.push_back("Duplicate node ID: " + n.id);
        }
        if (!IsKnownBlockKind(n.kind)) {
            res.valid = false;
            res.errors.push_back("Unknown block kind '" + n.kind + "' on node " + n.id);
        }
    }

    for (const auto& c : connections) {
        if (!nodeIds.count(c.fromNodeId)) {
            res.valid = false;
            res.errors.push_back("Connection " + c.id + " references missing source node " + c.fromNodeId);
        }
        if (!nodeIds.count(c.toNodeId)) {
            res.valid = false;
            res.errors.push_back("Connection " + c.id + " references missing target node " + c.toNodeId);
        }
        if (c.fromNodeId == c.toNodeId) {
            res.warnings.push_back("Self-loop detected on node " + c.fromNodeId + " (protected by VM step cap).");
        }
        hasIncoming.insert(c.toNodeId);
    }

    for (const auto& n : nodes) {
        if (!IsEventKind(n.kind) && !hasIncoming.count(n.id)) {
            res.warnings.push_back("Node '" + n.title + "' (" + n.id + ") is unreachable (no incoming connection).");
        }
    }

    return res;
}

std::string BlockGraph::GeneratePseudocode() const {
    std::ostringstream oss;
    oss << "// Non-executable Pseudocode Preview (ZRE Blocks Schema v" << schemaVersion << ")\n";
    for (const auto& v : variables) {
        oss << "var " << v.name << ": " << v.type << " = " << v.value << "\n";
    }
    if (!variables.empty()) oss << "\n";

    auto findNode = [&](const std::string& id) -> const BlockNode* {
        for (const auto& n : nodes) if (n.id == id) return &n;
        return nullptr;
    };

    for (const auto& ev : nodes) {
        if (!IsEventKind(ev.kind)) continue;
        oss << "event " << ev.kind << " (" << ev.title << "):\n";
        std::set<std::string> visited;
        std::string cur = ev.id;
        int guard = 0;
        while (guard++ < 32) {
            std::string nextId;
            for (const auto& c : connections) {
                if (c.fromNodeId == cur) {
                    nextId = c.toNodeId;
                    break;
                }
            }
            if (nextId.empty() || visited.count(nextId)) break;
            visited.insert(nextId);
            if (const auto* n = findNode(nextId)) {
                oss << "    " << n->kind << " -> " << n->title << "\n";
                cur = n->id;
            } else {
                break;
            }
        }
        oss << "\n";
    }
    return oss.str();
}

JsonValue BlockGraph::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["schemaVersion"] = schemaVersion;
    j["name"] = name;

    JsonValue va = JsonValue::MakeArray();
    for (const auto& v : variables) {
        JsonValue vj = JsonValue::MakeObject();
        vj["name"] = v.name;
        vj["type"] = v.type;
        vj["value"] = v.value;
        va.PushBack(std::move(vj));
    }
    j["variables"] = std::move(va);

    JsonValue na = JsonValue::MakeArray();
    for (const auto& n : nodes) {
        JsonValue nj = JsonValue::MakeObject();
        nj["id"] = n.id;
        nj["kind"] = n.kind;
        nj["category"] = n.category;
        nj["title"] = n.title;
        nj["x"] = n.x;
        nj["y"] = n.y;
        JsonValue pm = JsonValue::MakeObject();
        for (const auto& [k, val] : n.params) pm[k] = val;
        nj["params"] = std::move(pm);
        na.PushBack(std::move(nj));
    }
    j["nodes"] = std::move(na);

    JsonValue ca = JsonValue::MakeArray();
    for (const auto& c : connections) {
        JsonValue cj = JsonValue::MakeObject();
        cj["id"] = c.id;
        cj["fromNodeId"] = c.fromNodeId;
        cj["fromPort"] = c.fromPort;
        cj["toNodeId"] = c.toNodeId;
        ca.PushBack(std::move(cj));
    }
    j["connections"] = std::move(ca);
    return j;
}

bool BlockGraph::FromJson(const JsonValue& j) {
    if (!j.IsObject()) return false;
    schemaVersion = j.Get("schemaVersion").AsInt(1);
    name = j.Get("name").AsString("RaceRules");
    variables.clear();
    for (const auto& vj : j.Get("variables").AsArray()) {
        variables.push_back({vj.Get("name").AsString(), vj.Get("type").AsString("number"), vj.Get("value").AsString("0")});
    }
    nodes.clear();
    for (const auto& nj : j.Get("nodes").AsArray()) {
        BlockNode n;
        n.id = nj.Get("id").AsString();
        n.kind = nj.Get("kind").AsString();
        n.category = nj.Get("category").AsString();
        n.title = nj.Get("title").AsString();
        n.x = nj.Get("x").AsFloat(80.0f);
        n.y = nj.Get("y").AsFloat(80.0f);
        for (const auto& [k, v] : nj.Get("params").AsObject()) {
            n.params[k] = v.AsString();
        }
        nodes.push_back(std::move(n));
    }
    connections.clear();
    for (const auto& cj : j.Get("connections").AsArray()) {
        connections.push_back({
            cj.Get("id").AsString(),
            cj.Get("fromNodeId").AsString(),
            cj.Get("fromPort").AsString("exec"),
            cj.Get("toNodeId").AsString()
        });
    }
    return true;
}

void BlockVM::LoadGraph(const BlockGraph& graph) {
    graph_ = graph;
    ResetRuntimeVariables();
    trace_.clear();
}

void BlockVM::ResetRuntimeVariables() {
    runtimeVars_.clear();
    for (const auto& v : graph_.variables) {
        runtimeVars_[v.name] = v.value;
    }
}

BlockExecutionEffects BlockVM::ExecuteEvent(const std::string& eventKind, const BlockEventContext& ctx) {
    BlockExecutionEffects fx;
    auto findNode = [&](const std::string& id) -> const BlockNode* {
        for (const auto& n : graph_.nodes) if (n.id == id) return &n;
        return nullptr;
    };

    int steps = 0;
    for (const auto& startNode : graph_.nodes) {
        if (startNode.kind != eventKind) continue;

        if (eventKind == "OnSpeedAbove") {
            auto it = startNode.params.find("threshold");
            float thr = (it != startNode.params.end()) ? std::strtof(it->second.c_str(), nullptr) : 100.0f;
            if (ctx.speedKmh < thr) continue;
        }

        trace_.push_back({eventKind, startNode.id, "Triggered " + startNode.title});

        // Follow outgoing connections iteratively with loop step guard
        std::vector<std::string> queue;
        for (const auto& c : graph_.connections) {
            if (c.fromNodeId == startNode.id) queue.push_back(c.toNodeId);
        }

        while (!queue.empty()) {
            if (++steps > kMaxStepsPerEvent) {
                fx.haltedByLoopGuard = true;
                trace_.push_back({eventKind, "VM", "Halted by infinite-loop step guard (>256 steps)"});
                return fx;
            }

            std::string nodeId = queue.front();
            queue.erase(queue.begin());
            const BlockNode* node = findNode(nodeId);
            if (!node) continue;

            std::string outPort = "exec";
            if (node->kind == "IncrementVar") {
                std::string varName = node->params.count("var") ? node->params.at("var") : "";
                float amt = node->params.count("amount") ? std::strtof(node->params.at("amount").c_str(), nullptr) : 1.0f;
                float cur = std::strtof(runtimeVars_[varName].c_str(), nullptr);
                float nextVal = cur + amt;
                std::ostringstream oss;
                oss << nextVal;
                runtimeVars_[varName] = oss.str();
                trace_.push_back({eventKind, node->id, varName + " = " + runtimeVars_[varName]});
            } else if (node->kind == "SetVar") {
                std::string varName = node->params.count("var") ? node->params.at("var") : "";
                std::string val = node->params.count("value") ? node->params.at("value") : "0";
                runtimeVars_[varName] = val;
                trace_.push_back({eventKind, node->id, varName + " = " + val});
            } else if (node->kind == "CompareVar") {
                std::string varName = node->params.count("var") ? node->params.at("var") : "";
                std::string op = node->params.count("op") ? node->params.at("op") : ">=";
                float rhs = node->params.count("rhs") ? std::strtof(node->params.at("rhs").c_str(), nullptr) : 0.0f;
                float lhs = std::strtof(runtimeVars_[varName].c_str(), nullptr);
                bool cond = false;
                if (op == ">=") cond = (lhs >= rhs);
                else if (op == ">") cond = (lhs > rhs);
                else if (op == "<=") cond = (lhs <= rhs);
                else if (op == "<") cond = (lhs < rhs);
                else cond = (std::abs(lhs - rhs) < 1e-4f);
                outPort = cond ? "true" : "false";
                trace_.push_back({eventKind, node->id, varName + " " + op + " -> " + outPort});
            } else if (node->kind == "PlayAudio") {
                std::string cue = node->params.count("cue") ? node->params.at("cue") : "checkpoint_ping";
                fx.audioCues.push_back(cue);
                trace_.push_back({eventKind, node->id, "PlayAudio(" + cue + ")"});
            } else if (node->kind == "ShowToast") {
                std::string msg = node->params.count("message") ? node->params.at("message") : "Event!";
                fx.toasts.push_back(msg);
                trace_.push_back({eventKind, node->id, "ShowToast(" + msg + ")"});
            } else if (node->kind == "BoostVehicle") {
                float f = node->params.count("factor") ? std::strtof(node->params.at("factor").c_str(), nullptr) : 1.15f;
                fx.speedBoostFactor = std::clamp(f, 0.5f, 2.0f);
                trace_.push_back({eventKind, node->id, "BoostVehicle(" + std::to_string(fx.speedBoostFactor) + ")"});
            } else if (node->kind == "SetWeather") {
                std::string w = node->params.count("weather") ? node->params.at("weather") : "Clear";
                fx.newWeather = w;
                trace_.push_back({eventKind, node->id, "SetWeather(" + w + ")"});
            } else if (node->kind == "SetTimeOfDay") {
                float tod = node->params.count("hour") ? std::strtof(node->params.at("hour").c_str(), nullptr) : 12.0f;
                fx.newTimeOfDay = std::clamp(tod, 0.0f, 24.0f);
                trace_.push_back({eventKind, node->id, "SetTimeOfDay"});
            }

            for (const auto& c : graph_.connections) {
                if (c.fromNodeId == node->id && (c.fromPort == outPort || (c.fromPort == "exec" && outPort == "exec"))) {
                    queue.push_back(c.toNodeId);
                }
            }
        }
    }

    if (trace_.size() > 200) {
        trace_.erase(trace_.begin(), trace_.begin() + (trace_.size() - 200));
    }
    return fx;
}

std::string BlockVM::TraceJson() const {
    JsonValue root = JsonValue::MakeObject();
    JsonValue vars = JsonValue::MakeObject();
    for (const auto& [k, v] : runtimeVars_) vars[k] = v;
    root["variables"] = std::move(vars);

    JsonValue arr = JsonValue::MakeArray();
    for (const auto& t : trace_) {
        JsonValue item = JsonValue::MakeObject();
        item["event"] = t.eventKind;
        item["nodeId"] = t.nodeId;
        item["detail"] = t.detail;
        arr.PushBack(std::move(item));
    }
    root["trace"] = std::move(arr);
    return root.Dump(0);
}

} // namespace zre
