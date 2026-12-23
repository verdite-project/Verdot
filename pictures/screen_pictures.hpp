// The pictures mods keep on the screen of a game, each by a name of the mod's: where they go, how large, which is over which. A file is read
// once, and kept in the size it is shown in. One thread at a time.
#pragma once

#include <cstddef>
#include <cstdint>
#include <functional>
#include <memory>
#include <optional>
#include <span>
#include <string>
#include <string_view>
#include <vector>

#include "picture.hpp"

namespace verdot {

inline constexpr int kWholeScreen = 1000;           // places and sizes are thousandths
inline constexpr std::size_t kMostOnScreen = 64;

struct PicturePlace {
    int across = 0, down = 0;  // its left edge is at the screen's left at 0, its right edge at the right at 1000
    int height = 0;            // of the screen's; its own shape says how wide it is
    int part = kWholeScreen;   // of its width, from the left, that is shown
};

class ScreenPictures {
public:
    // The bytes of "my-mod/ui/heart.png"; none when there is no such file
    using Reader = std::function<std::optional<std::vector<std::byte>>(std::string_view)>;

    // On a screen of width * height pixels that fills 4:3, whatever shape they are
    struct Placed {
        const Picture *pixels; // all of it, in the size it is shown in; good until the next call
        int left, top;         // may be outside the screen
        int part;              // so many of its columns are shown
    };

    explicit ScreenPictures(Reader read) : read_(std::move(read)) {}

    // New, or in place of the mod's picture of that name. "", or why it cannot be
    std::string show(std::string_view mod, std::string_view name, std::string_view file, PicturePlace place);
    void hide(std::string_view mod, std::string_view name);
    void clear();

    std::size_t size() const { return shown_.size(); }
    // Another number after each change
    unsigned change() const { return change_; }

    // Number `at` of size(), the lowest first. None when nothing of it is to be seen
    std::optional<Placed> placed(std::size_t at, int width, int height);
    // All of them over `rgba`. What was see-through there (alpha 0) and gets a picture has its alpha afterwards
    void draw(std::span<std::uint8_t> rgba, int width, int height);

private:
    struct File {
        std::string name;
        Picture whole;
        Picture sized; // as it was shown last
    };
    struct Shown {
        std::string mod, name;
        std::shared_ptr<File> file;
        PicturePlace place;
    };

    std::vector<Shown>::iterator find(std::string_view mod, std::string_view name);
    std::shared_ptr<File> file_named(const std::string &name, std::string &problem);

    Reader read_;
    std::vector<std::shared_ptr<File>> files_; // the last used last
    std::vector<Shown> shown_;                 // the lowest first
    unsigned change_ = 0;
};

} // namespace verdot
