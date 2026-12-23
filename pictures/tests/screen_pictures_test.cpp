// screen_pictures.hpp: where they go, how large, how much of one is shown, which is over which, and what is refused.
// screen_pictures_test SHADES.PNG (64 * 32: red rises to the right, opaque)
#include "screen_pictures.hpp"

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <fstream>
#include <iterator>
#include <optional>
#include <span>
#include <string>
#include <string_view>
#include <vector>

namespace {

constexpr int kWidth = 320, kHeight = 240;

int failures = 0;
std::vector<std::byte> shades;
int files_read = 0;

verdot::ScreenPictures pictures([](std::string_view file) -> std::optional<std::vector<std::byte>> {
    files_read++;
    return file == "m/shades.png" ? std::optional(shades) : file == "m/damaged.png" ? std::optional(std::vector(shades.begin(), shades.begin() + 60)) : std::nullopt;
});

void check(bool good, const char *what) {
    if (!good) {
        std::printf("FAIL %s\n", what);
        failures++;
    }
}

struct Drawn {
    std::vector<std::uint8_t> rgba;
    int left = kWidth, top = kHeight, right = -1, bottom = -1; // of what a picture is at

    std::uint8_t at(int x, int y, int channel) const { return rgba[(static_cast<std::size_t>(y) * kWidth + static_cast<std::size_t>(x)) * 4 + static_cast<std::size_t>(channel)]; }
};

// Over nothing
Drawn drawn() {
    Drawn out;
    out.rgba.assign(std::size_t{kWidth} * kHeight * 4, 0);
    pictures.draw(out.rgba, kWidth, kHeight);
    for (int y = 0; y < kHeight; y++) {
        for (int x = 0; x < kWidth; x++) {
            if (out.at(x, y, 3) != 0) {
                out.left = std::min(out.left, x), out.right = std::max(out.right, x);
                out.top = std::min(out.top, y), out.bottom = std::max(out.bottom, y);
            }
        }
    }
    return out;
}

bool covers(const Drawn &picture, std::array<int, 4> box) {
    return std::array{picture.left, picture.top, picture.right, picture.bottom} == box;
}

bool show(std::string_view name, verdot::PicturePlace place, std::string_view file = "shades.png") {
    return pictures.show("m", name, file, place).empty();
}

} // namespace

int main(int count, char **args) {
    if (count != 2) {
        return 2;
    }
    std::ifstream in(args[1], std::ios::binary);
    std::transform(std::istreambuf_iterator<char>(in), {}, std::back_inserter(shades), [](char c) { return static_cast<std::byte>(c); });

    check(show("a", {0, 0, 500, 1000}) && covers(drawn(), {0, 0, 239, 119}), "half the height, twice as wide as high, at the top left");
    check(show("a", {1000, 1000, 500, 1000}) && covers(drawn(), {80, 120, 319, 239}), "at the bottom right");
    check(show("a", {500, 500, 500, 250}) && covers(drawn(), {40, 60, 99, 179}), "a quarter of it, from its left");
    check(show("a", {0, 0, 1000, 1000}) && covers(drawn(), {0, 0, 319, 239}), "wider than the screen");
    check(show("a", {-50, 9000, 500, 5000}) && covers(drawn(), {0, 120, 239, 239}), "numbers out of range are the nearest that are not");
    check(show("a", {0, 0, 500, 0}) && drawn().right == -1 && show("a", {0, 0, 0, 1000}) && drawn().right == -1, "none of it, and none high");
    check(files_read == 1, "a file is read once");
    check(pictures.size() == 1, "one name is one picture");

    check(show("a", {0, 0, 500, 1000}) && show("b", {250, 0, 500, 1000}), "two");
    const Drawn two = drawn();
    check(two.at(21, 5, 0) < 40 && two.at(19, 5, 0) > 15, "the later one is over the first");
    const unsigned before = pictures.change();
    pictures.hide("m", "b");
    check(pictures.change() != before && covers(drawn(), {0, 0, 239, 119}), "one is taken away");
    pictures.hide("m", "none");

    std::vector<std::uint8_t> under(std::size_t{kWidth} * kHeight * 4, 90);
    pictures.draw(std::span(under).first(std::size_t{160} * 240 * 4), 160, 240); // (pixels twice as wide as high)
    check(under[(119 * 160 + 119) * 4 + 3] == 255 && under[(119 * 160 + 120) * 4 + 3] == 90, "its shape on a screen of other pixels");

    check(!show("c", {0, 0, 500, 1000}, "none.png") && !show("c", {0, 0, 500, 1000}, "damaged.png") && pictures.size() == 1, "no such file, and a damaged one");
    check(pictures.show("m", "c", "none.png", {}).find("m/none.png") != std::string::npos, "the file is named");
    for (std::size_t i = 1; i < verdot::kMostOnScreen; i++) {
        check(show(std::to_string(i), {0, 0, 100, 1000}), "as many as there is room for");
    }
    check(!show("more", {0, 0, 100, 1000}) && show("a", {0, 0, 100, 1000}), "no more, but another in place of one");

    pictures.clear();
    check(pictures.size() == 0 && drawn().right == -1, "all as before");
    std::printf("%d failed\n", failures);
    return failures == 0 ? 0 : 1;
}
