#pragma once

#include "Core/Json.hpp"

#include <map>
#include <string>
#include <vector>

namespace zre {

struct BlockVariable {
    std::string name;
    std::string type = "number"; // number, string, bool
    std::string value = "0";
};

struct BlockNode {
    std::string id;
    std::string kind;     // OnRaceStart, OnCheckpoint, OnLapComplete, OnRaceFinish, OnSpeedAbove, CompareVar, IncrementVar, SetVar, PlayAudio, ShowToast, BoostVehicle, SetWeather, SetTimeOfDay
    std::string category; // Events, Racing, Vehicles, Environment, Audio, UI, Logic, Variables
    std::string title;
    float x = 80.0f;
    float y = 80.0f;
    std::map<std::string, std::string> params;
};

struct BlockConnection {
    std::string id;
    std::string fromNodeId;
    std::string fromPort = "exec"; // exec, true, false
    std::string toNodeId;
};

struct BlockValidationResult {
    bool valid = true;
    std::vector<std::string> errors;
    std::vector<std::string> warnings;
    std::string ToJson() const;
};

struct BlockEventContext {
    float speedKmh = 0.0f;
    int currentLap = 1;
    int checkpointIndex = 0;
    int position = 1;
};

struct BlockExecutionEffects {
    std::vector<std::string> audioCues;
    std::vector<std::string> toasts;
    float speedBoostFactor = 1.0f;
    std::string newWeather;
    float newTimeOfDay = -1.0f;
    bool haltedByLoopGuard = false;
};

struct BlockTraceEntry {
    std::string eventKind;
    std::string nodeId;
    std::string detail;
};

class BlockGraph {
public:
    int schemaVersion = 1;
    std::string name = "RaceRules";
    std::vector<BlockVariable> variables;
    std::vector<BlockNode> nodes;
    std::vector<BlockConnection> connections;

    static BlockGraph FromRecipe(const std::string& recipeName);
    BlockValidationResult Validate() const;
    std::string GeneratePseudocode() const;
    JsonValue ToJson() const;
    bool FromJson(const JsonValue& j);
};

class BlockVM {
public:
    static constexpr int kMaxStepsPerEvent = 256;

    void LoadGraph(const BlockGraph& graph);
    BlockGraph& GraphMut() { return graph_; }
    const BlockGraph& Graph() const { return graph_; }

    void ResetRuntimeVariables();
    BlockExecutionEffects ExecuteEvent(const std::string& eventKind, const BlockEventContext& ctx);
    const std::vector<BlockTraceEntry>& Trace() const { return trace_; }
    std::string TraceJson() const;
    void ClearTrace() { trace_.clear(); }

private:
    BlockGraph graph_;
    std::map<std::string, std::string> runtimeVars_;
    std::vector<BlockTraceEntry> trace_;
};

} // namespace zre
