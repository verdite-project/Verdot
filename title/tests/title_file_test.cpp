#include "title_file.hpp"

#include <cstdio>

namespace {

int failures = 0;

void check(bool good, const char *what) {
    if (!good) {
        std::printf("FAIL %s\n", what);
        failures++;
    }
}

} // namespace

int main() {
    const auto all = verdot::read_title(R"({"format": 1, "picture": "title.png", "music": "music/a.ogg", "loudness": 50, "skip": ["logos", "ending"]})");
    check(all.title && all.problems.empty(), "a whole one is read");
    check(all.title->picture == "title.png" && all.title->music == "music/a.ogg" && all.title->loudness == 0.5F, "its files");
    check(all.title->skips_logos && !all.title->skips_opening && all.title->skips_ending, "what it skips");

    const auto none = verdot::read_title("{}");
    check(none.title && none.problems.empty() && none.title->picture.empty() && none.title->loudness == 1.0F && !none.title->skips_logos, "an empty one changes nothing");

    const auto wrong = verdot::read_title(R"({"picture": "title.jpg", "music": 4, "loudness": -1, "skip": ["credits", 3]})");
    check(wrong.title && wrong.problems.size() == 5, "each thing that is wrong is said");
    check(wrong.title->picture.empty() && wrong.title->music.empty(), "and left out");
    check(!verdot::read_title("[1").title && verdot::read_title("").problems.size() == 1, "one that cannot be read");
    std::puts(failures == 0 ? "title: ok" : "title: failed");
    return failures == 0 ? 0 : 1;
}
