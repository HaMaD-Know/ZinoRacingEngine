#pragma once

#include "Core/Scene.hpp"
#include <functional>
#include <string>
#include <vector>

namespace zre {

struct EditorCommand {
    std::string label;
    std::function<void(Scene&)> redoFn;
    std::function<void(Scene&)> undoFn;
};

class CommandStack {
public:
    void Execute(Scene& scene, EditorCommand cmd);
    void RecordExecuted(EditorCommand cmd);
    bool Undo(Scene& scene);
    bool Redo(Scene& scene);
    void Clear();

    bool CanUndo() const { return !undoStack_.empty(); }
    bool CanRedo() const { return !redoStack_.empty(); }
    std::string GetUndoLabel() const { return undoStack_.empty() ? "" : undoStack_.back().label; }
    std::string GetRedoLabel() const { return redoStack_.empty() ? "" : redoStack_.back().label; }

    bool IsDirty() const { return dirty_; }
    void MarkClean() { dirty_ = false; }
    void MarkDirty() { dirty_ = true; }

private:
    std::vector<EditorCommand> undoStack_;
    std::vector<EditorCommand> redoStack_;
    bool dirty_ = false;
    static constexpr size_t kMaxHistory = 200;
};

} // namespace zre
