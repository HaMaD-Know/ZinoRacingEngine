#pragma once

#include <cstdint>
#include <mutex>
#include <string>
#include <vector>

namespace zre {

enum class LogLevel {
    Debug = 0,
    Info = 1,
    Warning = 2,
    Error = 3
};

struct LogEntry {
    uint64_t id = 0;
    std::string timestamp;
    LogLevel level = LogLevel::Info;
    std::string category;
    std::string message;
};

class Logger {
public:
    void Log(LogLevel level, const std::string& category, const std::string& message);
    void Info(const std::string& category, const std::string& message) { Log(LogLevel::Info, category, message); }
    void Warn(const std::string& category, const std::string& message) { Log(LogLevel::Warning, category, message); }
    void Error(const std::string& category, const std::string& message) { Log(LogLevel::Error, category, message); }
    void Debug(const std::string& category, const std::string& message) { Log(LogLevel::Debug, category, message); }

    std::vector<LogEntry> GetEntries() const;
    std::string ToJson() const;
    void Clear();

private:
    mutable std::mutex mutex_;
    std::vector<LogEntry> entries_;
    uint64_t nextId_ = 1;
    static constexpr size_t kMaxEntries = 1000;
};

} // namespace zre
