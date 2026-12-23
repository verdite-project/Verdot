// A mod's title.json: what is seen and heard before the game begins, and which of the game's own pieces around it are left out. No state:
// any thread. The files it names are the game's to find.
#pragma once

#include <optional>
#include <string>
#include <string_view>
#include <vector>

namespace verdot {

struct TitleFile {
    std::string picture;   // a PNG file in the mod's folder; "": the game's own title
    std::string music;     // an .ogg or .wav there; "": the game's own
    float loudness = 1.0F; // of the music: 1 as the file has it
    bool skips_logos = false, skips_opening = false, skips_ending = false;
};

struct ReadTitle {
    std::optional<TitleFile> title; // none: it is no such file
    std::vector<std::string> problems;
};

ReadTitle read_title(std::string_view json);

} // namespace verdot
