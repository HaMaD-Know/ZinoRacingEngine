#pragma once

#include <cctype>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <sstream>
#include <string>
#include <variant>
#include <vector>

namespace zre {

class JsonValue {
public:
    enum class Type { Null, Bool, Number, String, Array, Object };

    using Array = std::vector<JsonValue>;
    using Object = std::map<std::string, JsonValue>;

    JsonValue() : data_(std::monostate{}) {}
    JsonValue(std::nullptr_t) : data_(std::monostate{}) {}
    JsonValue(bool b) : data_(b) {}
    JsonValue(int i) : data_(static_cast<double>(i)) {}
    JsonValue(uint32_t u) : data_(static_cast<double>(u)) {}
    JsonValue(uint64_t u) : data_(static_cast<double>(u)) {}
    JsonValue(float f) : data_(static_cast<double>(f)) {}
    JsonValue(double d) : data_(d) {}
    JsonValue(const char* s) : data_(std::string(s ? s : "")) {}
    JsonValue(std::string s) : data_(std::move(s)) {}
    JsonValue(Array a) : data_(std::move(a)) {}
    JsonValue(Object o) : data_(std::move(o)) {}

    static JsonValue MakeArray() { return JsonValue(Array{}); }
    static JsonValue MakeObject() { return JsonValue(Object{}); }

    Type GetType() const {
        return static_cast<Type>(data_.index());
    }

    bool IsNull() const { return GetType() == Type::Null; }
    bool IsBool() const { return GetType() == Type::Bool; }
    bool IsNumber() const { return GetType() == Type::Number; }
    bool IsString() const { return GetType() == Type::String; }
    bool IsArray() const { return GetType() == Type::Array; }
    bool IsObject() const { return GetType() == Type::Object; }

    bool AsBool(bool def = false) const {
        if (auto p = std::get_if<bool>(&data_)) return *p;
        return def;
    }

    double AsDouble(double def = 0.0) const {
        if (auto p = std::get_if<double>(&data_)) return *p;
        return def;
    }

    float AsFloat(float def = 0.0f) const {
        return static_cast<float>(AsDouble(def));
    }

    int AsInt(int def = 0) const {
        return static_cast<int>(AsDouble(def));
    }

    uint64_t AsUInt64(uint64_t def = 0) const {
        if (auto p = std::get_if<double>(&data_)) {
            return *p >= 0.0 ? static_cast<uint64_t>(*p) : def;
        }
        return def;
    }

    std::string AsString(const std::string& def = "") const {
        if (auto p = std::get_if<std::string>(&data_)) return *p;
        return def;
    }

    const Array& AsArray() const {
        static const Array empty;
        if (auto p = std::get_if<Array>(&data_)) return *p;
        return empty;
    }

    Array& AsArrayMut() {
        if (!IsArray()) data_ = Array{};
        return std::get<Array>(data_);
    }

    const Object& AsObject() const {
        static const Object empty;
        if (auto p = std::get_if<Object>(&data_)) return *p;
        return empty;
    }

    Object& AsObjectMut() {
        if (!IsObject()) data_ = Object{};
        return std::get<Object>(data_);
    }

    bool Has(const std::string& key) const {
        if (auto p = std::get_if<Object>(&data_)) {
            return p->find(key) != p->end();
        }
        return false;
    }

    const JsonValue& Get(const std::string& key) const {
        static const JsonValue nullVal;
        if (auto p = std::get_if<Object>(&data_)) {
            auto it = p->find(key);
            if (it != p->end()) return it->second;
        }
        return nullVal;
    }

    JsonValue& operator[](const std::string& key) {
        return AsObjectMut()[key];
    }

    void PushBack(JsonValue v) {
        AsArrayMut().push_back(std::move(v));
    }

    std::string Dump(int indent = 2) const {
        std::string out;
        DumpImpl(out, indent, 0);
        return out;
    }

    static bool Parse(const std::string& text, JsonValue& out, std::string* err = nullptr) {
        size_t pos = 0;
        SkipWS(text, pos);
        if (!ParseValue(text, pos, out, err)) return false;
        SkipWS(text, pos);
        if (pos != text.size()) {
            if (err) *err = "Trailing characters after JSON value";
            return false;
        }
        return true;
    }

private:
    std::variant<std::monostate, bool, double, std::string, Array, Object> data_;

    static void EscapeString(std::string& out, const std::string& s) {
        out.push_back('"');
        for (unsigned char c : s) {
            switch (c) {
                case '"': out += "\\\""; break;
                case '\\': out += "\\\\"; break;
                case '\b': out += "\\b"; break;
                case '\f': out += "\\f"; break;
                case '\n': out += "\\n"; break;
                case '\r': out += "\\r"; break;
                case '\t': out += "\\t"; break;
                default:
                    if (c < 0x20) {
                        char buf[8];
                        std::snprintf(buf, sizeof(buf), "\\u%04x", c);
                        out += buf;
                    } else {
                        out.push_back(static_cast<char>(c));
                    }
                    break;
            }
        }
        out.push_back('"');
    }

    void DumpImpl(std::string& out, int indent, int depth) const {
        switch (GetType()) {
            case Type::Null: out += "null"; break;
            case Type::Bool: out += AsBool() ? "true" : "false"; break;
            case Type::Number: {
                double d = AsDouble();
                if (!std::isfinite(d)) {
                    out += "0";
                } else if (std::floor(d) == d && std::abs(d) < 9e15) {
                    std::ostringstream oss;
                    oss << static_cast<long long>(d);
                    out += oss.str();
                } else {
                    std::ostringstream oss;
                    oss.precision(7);
                    oss << d;
                    out += oss.str();
                }
                break;
            }
            case Type::String:
                EscapeString(out, AsString());
                break;
            case Type::Array: {
                const auto& arr = AsArray();
                if (arr.empty()) {
                    out += "[]";
                    break;
                }
                out += "[";
                for (size_t i = 0; i < arr.size(); ++i) {
                    if (i > 0) out += ",";
                    if (indent > 0) {
                        out.push_back('\n');
                        out.append((depth + 1) * indent, ' ');
                    }
                    arr[i].DumpImpl(out, indent, depth + 1);
                }
                if (indent > 0) {
                    out.push_back('\n');
                    out.append(depth * indent, ' ');
                }
                out += "]";
                break;
            }
            case Type::Object: {
                const auto& obj = AsObject();
                if (obj.empty()) {
                    out += "{}";
                    break;
                }
                out += "{";
                size_t idx = 0;
                for (const auto& [k, v] : obj) {
                    if (idx++ > 0) out += ",";
                    if (indent > 0) {
                        out.push_back('\n');
                        out.append((depth + 1) * indent, ' ');
                    }
                    EscapeString(out, k);
                    out += (indent > 0 ? ": " : ":");
                    v.DumpImpl(out, indent, depth + 1);
                }
                if (indent > 0) {
                    out.push_back('\n');
                    out.append(depth * indent, ' ');
                }
                out += "}";
                break;
            }
        }
    }

    static void SkipWS(const std::string& s, size_t& pos) {
        while (pos < s.size() && (s[pos] == ' ' || s[pos] == '\t' || s[pos] == '\r' || s[pos] == '\n')) {
            ++pos;
        }
    }

    static bool ParseString(const std::string& s, size_t& pos, std::string& out, std::string* err) {
        if (pos >= s.size() || s[pos] != '"') {
            if (err) *err = "Expected '\"'";
            return false;
        }
        ++pos;
        out.clear();
        while (pos < s.size()) {
            char c = s[pos++];
            if (c == '"') return true;
            if (c == '\\') {
                if (pos >= s.size()) {
                    if (err) *err = "Unterminated escape";
                    return false;
                }
                char e = s[pos++];
                switch (e) {
                    case '"': out.push_back('"'); break;
                    case '\\': out.push_back('\\'); break;
                    case '/': out.push_back('/'); break;
                    case 'b': out.push_back('\b'); break;
                    case 'f': out.push_back('\f'); break;
                    case 'n': out.push_back('\n'); break;
                    case 'r': out.push_back('\r'); break;
                    case 't': out.push_back('\t'); break;
                    case 'u': {
                        if (pos + 4 > s.size()) {
                            if (err) *err = "Invalid unicode escape";
                            return false;
                        }
                        unsigned int cp = 0;
                        for (int i = 0; i < 4; ++i) {
                            char h = s[pos++];
                            cp <<= 4;
                            if (h >= '0' && h <= '9') cp |= (h - '0');
                            else if (h >= 'a' && h <= 'f') cp |= (h - 'a' + 10);
                            else if (h >= 'A' && h <= 'F') cp |= (h - 'A' + 10);
                            else {
                                if (err) *err = "Invalid hex digit in \\u escape";
                                return false;
                            }
                        }
                        if (cp < 0x80) {
                            out.push_back(static_cast<char>(cp));
                        } else if (cp < 0x800) {
                            out.push_back(static_cast<char>(0xC0 | (cp >> 6)));
                            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
                        } else {
                            out.push_back(static_cast<char>(0xE0 | (cp >> 12)));
                            out.push_back(static_cast<char>(0x80 | ((cp >> 6) & 0x3F)));
                            out.push_back(static_cast<char>(0x80 | (cp & 0x3F)));
                        }
                        break;
                    }
                    default:
                        if (err) *err = "Unknown escape sequence";
                        return false;
                }
            } else {
                out.push_back(c);
            }
        }
        if (err) *err = "Unterminated string";
        return false;
    }

    static bool ParseValue(const std::string& s, size_t& pos, JsonValue& out, std::string* err) {
        SkipWS(s, pos);
        if (pos >= s.size()) {
            if (err) *err = "Unexpected end of JSON";
            return false;
        }
        char c = s[pos];
        if (c == 'n' && s.compare(pos, 4, "null") == 0) {
            pos += 4;
            out = JsonValue(nullptr);
            return true;
        }
        if (c == 't' && s.compare(pos, 4, "true") == 0) {
            pos += 4;
            out = JsonValue(true);
            return true;
        }
        if (c == 'f' && s.compare(pos, 5, "false") == 0) {
            pos += 5;
            out = JsonValue(false);
            return true;
        }
        if (c == '"') {
            std::string str;
            if (!ParseString(s, pos, str, err)) return false;
            out = JsonValue(std::move(str));
            return true;
        }
        if (c == '[') {
            ++pos;
            Array arr;
            SkipWS(s, pos);
            if (pos < s.size() && s[pos] == ']') {
                ++pos;
                out = JsonValue(std::move(arr));
                return true;
            }
            while (pos < s.size()) {
                JsonValue elem;
                if (!ParseValue(s, pos, elem, err)) return false;
                arr.push_back(std::move(elem));
                SkipWS(s, pos);
                if (pos < s.size() && s[pos] == ',') {
                    ++pos;
                    continue;
                }
                if (pos < s.size() && s[pos] == ']') {
                    ++pos;
                    out = JsonValue(std::move(arr));
                    return true;
                }
                if (err) *err = "Expected ',' or ']' in array";
                return false;
            }
            if (err) *err = "Unterminated array";
            return false;
        }
        if (c == '{') {
            ++pos;
            Object obj;
            SkipWS(s, pos);
            if (pos < s.size() && s[pos] == '}') {
                ++pos;
                out = JsonValue(std::move(obj));
                return true;
            }
            while (pos < s.size()) {
                SkipWS(s, pos);
                std::string key;
                if (!ParseString(s, pos, key, err)) return false;
                SkipWS(s, pos);
                if (pos >= s.size() || s[pos] != ':') {
                    if (err) *err = "Expected ':' after object key";
                    return false;
                }
                ++pos;
                JsonValue val;
                if (!ParseValue(s, pos, val, err)) return false;
                obj[std::move(key)] = std::move(val);
                SkipWS(s, pos);
                if (pos < s.size() && s[pos] == ',') {
                    ++pos;
                    continue;
                }
                if (pos < s.size() && s[pos] == '}') {
                    ++pos;
                    out = JsonValue(std::move(obj));
                    return true;
                }
                if (err) *err = "Expected ',' or '}' in object";
                return false;
            }
            if (err) *err = "Unterminated object";
            return false;
        }
        if (c == '-' || std::isdigit(static_cast<unsigned char>(c))) {
            const char* start = s.c_str() + pos;
            char* endPtr = nullptr;
            double val = std::strtod(start, &endPtr);
            if (endPtr == start) {
                if (err) *err = "Invalid number";
                return false;
            }
            pos += static_cast<size_t>(endPtr - start);
            out = JsonValue(val);
            return true;
        }
        if (err) *err = std::string("Unexpected character in JSON: ") + c;
        return false;
    }
};

} // namespace zre
