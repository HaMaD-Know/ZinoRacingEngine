#include "Core/Logger.hpp"
#include "Core/Json.hpp"

#include <chrono>
#include <cstdio>
#include <ctime>

namespace zre {

static std::string CurrentTimestamp() {
    auto now = std::chrono::system_clock::now();
    std::time_t tt = std::chrono::system_clock::to_time_t(now);
    std::tm tmBuf{};
#ifdef _WIN32
    localtime_s(&tmBuf, &tt);
#else
    localtime_r(&tt, &tmBuf);
#endif
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(now.time_since_epoch()).count() % 1000;
    char buf[32];
    std::snprintf(buf, sizeof(buf), "%02d:%02d:%02d.%03lld",
                  tmBuf.tm_hour, tmBuf.tm_min, tmBuf.tm_sec, static_cast<long long>(ms));
    return std::string(buf);
}

static const char* LevelToString(LogLevel level) {
    switch (level) {
        case LogLevel::Debug: return "debug";
        case LogLevel::Info: return "info";
        case LogLevel::Warning: return "warning";
        case LogLevel::Error: return "error";
    }
    return "info";
}

void Logger::Log(LogLevel level, const std::string& category, const std::string& message) {
    std::lock_guard<std::mutex> lock(mutex_);
    if (entries_.size() >= kMaxEntries) {
        entries_.erase(entries_.begin(), entries_.begin() + (kMaxEntries / 4));
    }
    LogEntry entry;
    entry.id = nextId_++;
    entry.timestamp = CurrentTimestamp();
    entry.level = level;
    entry.category = category;
    entry.message = message;
    entries_.push_back(std::move(entry));
}

std::vector<LogEntry> Logger::GetEntries() const {
    std::lock_guard<std::mutex> lock(mutex_);
    return entries_;
}

std::string Logger::ToJson() const {
    std::lock_guard<std::mutex> lock(mutex_);
    JsonValue arr = JsonValue::MakeArray();
    for (const auto& e : entries_) {
        JsonValue item = JsonValue::MakeObject();
        item["id"] = e.id;
        item["timestamp"] = e.timestamp;
        item["level"] = LevelToString(e.level);
        item["category"] = e.category;
        item["message"] = e.message;
        arr.PushBack(std::move(item));
    }
    return arr.Dump(0);
}

void Logger::Clear() {
    std::lock_guard<std::mutex> lock(mutex_);
    entries_.clear();
}

} // namespace zre
