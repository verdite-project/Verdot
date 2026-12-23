#include "title_file.hpp"

#include <algorithm>
#include <array>
#include <memory>
#include <span>
#include <utility>

#include "cJSON.h"

namespace verdot {

namespace {

constexpr double kMostLoudness = 400; // percent

constexpr std::array<std::pair<std::string_view, bool TitleFile::*>, 3> kSkips = {{{"logos", &TitleFile::skips_logos},
                                                                                {"opening", &TitleFile::skips_opening},
                                                                                {"ending", &TitleFile::skips_ending}}};

// A file's name that ends in one of `endings`; "" and a problem for anything else
std::string file_of(const cJSON *root, const char *field, std::span<const std::string_view> endings, std::vector<std::string> &problems) {
    const cJSON *value = cJSON_GetObjectItemCaseSensitive(root, field);
    if (value == nullptr) {
        return "";
    }
    const char *text = cJSON_GetStringValue(value);
    const std::string_view name = text != nullptr ? text : "";
    if (std::ranges::none_of(endings, [&](std::string_view ending) { return name.size() > ending.size() && name.ends_with(ending); })) {
        std::string problem = "\"" + std::string(field) + "\" is a file of the mod's that ends in";
        for (std::size_t i = 0; i < endings.size(); i++) {
            problem += (i == 0 ? " " : " or ") + std::string(endings[i]);
        }
        problems.push_back(problem);
        return "";
    }
    return std::string(name);
}

} // namespace

ReadTitle read_title(std::string_view json) {
    static constexpr std::array<std::string_view, 1> kPictures = {".png"};
    static constexpr std::array<std::string_view, 2> kSounds = {".ogg", ".wav"};
    const std::unique_ptr<cJSON, decltype(&cJSON_Delete)> root(cJSON_ParseWithLength(json.data(), json.size()), &cJSON_Delete);
    ReadTitle out;
    if (!cJSON_IsObject(root.get())) {
        out.problems.emplace_back("it cannot be read");
        return out;
    }
    TitleFile &title = out.title.emplace();
    title.picture = file_of(root.get(), "picture", kPictures, out.problems);
    title.music = file_of(root.get(), "music", kSounds, out.problems);
    if (const cJSON *loudness = cJSON_GetObjectItemCaseSensitive(root.get(), "loudness"); loudness != nullptr) {
        if (cJSON_IsNumber(loudness) && loudness->valuedouble >= 0 && loudness->valuedouble <= kMostLoudness) {
            title.loudness = static_cast<float>(loudness->valuedouble / 100);
        } else {
            out.problems.emplace_back("\"loudness\" is percent, 0 to 400");
        }
    }
    const cJSON *value = nullptr;
    cJSON_ArrayForEach(value, cJSON_GetObjectItemCaseSensitive(root.get(), "skip")) {
        const char *text = cJSON_GetStringValue(value);
        const auto *const found = std::ranges::find(kSkips, std::string_view(text != nullptr ? text : ""), &std::pair<std::string_view, bool TitleFile::*>::first);
        if (found == kSkips.end()) {
            out.problems.emplace_back("\"skip\" is a list of \"logos\", \"opening\" and \"ending\"");
            continue;
        }
        title.*(found->second) = true;
    }
    return out;
}

} // namespace verdot
