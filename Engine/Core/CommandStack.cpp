#include "Core/CommandStack.hpp"

namespace zre {

void CommandStack::Execute(Scene& scene, EditorCommand cmd) {
    if (cmd.redoFn) cmd.redoFn(scene);
    RecordExecuted(std::move(cmd));
}

void CommandStack::RecordExecuted(EditorCommand cmd) {
    if (undoStack_.size() >= kMaxHistory) {
        undoStack_.erase(undoStack_.begin());
    }
    undoStack_.push_back(std::move(cmd));
    redoStack_.clear();
    dirty_ = true;
}

bool CommandStack::Undo(Scene& scene) {
    if (undoStack_.empty()) return false;
    EditorCommand cmd = std::move(undoStack_.back());
    undoStack_.pop_back();
    if (cmd.undoFn) cmd.undoFn(scene);
    redoStack_.push_back(std::move(cmd));
    dirty_ = true;
    return true;
}

bool CommandStack::Redo(Scene& scene) {
    if (redoStack_.empty()) return false;
    EditorCommand cmd = std::move(redoStack_.back());
    redoStack_.pop_back();
    if (cmd.redoFn) cmd.redoFn(scene);
    undoStack_.push_back(std::move(cmd));
    dirty_ = true;
    return true;
}

void CommandStack::Clear() {
    undoStack_.clear();
    redoStack_.clear();
    dirty_ = false;
}

} // namespace zre
