// picture.hpp: a file read, cut to the screen, in fewer colours; and damaged files. picture_test SHADES.PNG (64 * 32: red rises to the
// right and blue falls, green rises downwards)
#include "picture.hpp"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <iterator>
#include <random>

namespace {

int failures = 0;

void check(bool good, const char *what) {
    if (!good) {
        std::printf("FAIL %s\n", what);
        failures++;
    }
}

std::vector<std::byte> bytes_of(const char *path) {
    std::ifstream file(path, std::ios::binary);
    std::vector<std::byte> out;
    std::transform(std::istreambuf_iterator<char>(file), {}, std::back_inserter(out), [](char c) { return static_cast<std::byte>(c); });
    return out;
}

double mean_off(const verdot::Picture &picture, const verdot::Paletted &paletted) {
    double off = 0;
    for (std::size_t i = 0; i < paletted.pixels.size(); i++) {
        for (std::size_t c = 0; c < 3; c++) {
            off += std::abs(picture.rgba[i * 4 + c] - paletted.palette[paletted.pixels[i]][c]);
        }
    }
    return off / static_cast<double>(paletted.pixels.size() * 3);
}

} // namespace

int main(int count, char **args) {
    if (count != 2) {
        return 2;
    }
    const std::vector<std::byte> file = bytes_of(args[1]);
    std::string problem;
    const auto shades = verdot::read_png(file, problem);
    if (!shades) {
        std::printf("FAIL reading: %s\n", problem.c_str());
        return 1;
    }
    check(shades->width == 64 && shades->height == 32, "its size");
    check(shades->rgba[4] == 4 && shades->rgba[5] == 0 && shades->rgba[6] == 251 && shades->rgba[7] == 255, "its second pixel");

    // 64 * 32 is wider than 4:3: 42.7 of its columns are shown, from 10.7 on
    const verdot::Picture small = verdot::for_screen(*shades, 8, 4);
    check(small.width == 8 && small.height == 4 && small.rgba.size() == 8 * 4 * 4, "the size asked for");
    check(std::abs(small.rgba[0] - 51) <= 2 && std::abs(small.rgba[1] - 28) <= 2, "the mean of what a pixel covers");
    const verdot::Picture large = verdot::for_screen(*shades, 640, 448);
    check(std::abs(large.rgba[0] - 41) <= 3 && std::abs(large.rgba[large.rgba.size() - 4] - 211) <= 3, "enlarged");

    const auto pixels = verdot::in_15_bits(large);
    check(pixels.size() == 640 * 448 && std::ranges::find(pixels, 0) == pixels.end(), "none is see-through");
    const verdot::Picture white{4, 4, std::vector<std::uint8_t>(64, 255)};
    check(std::ranges::all_of(verdot::in_15_bits(white), [](auto pixel) { return pixel == 0x7FFF; }), "white is white");

    const verdot::Paletted few = verdot::in_256_colours(large, 0, 0, 640, 448);
    check(few.pixels.size() == 640 * 448 && mean_off(large, few) < 8, "256 colours are near");
    const verdot::Paletted part = verdot::in_256_colours(white, 1, 2, 3, 2);
    check(part.pixels.size() == 6 && part.palette[part.pixels[0]] == std::array<std::uint8_t, 4>{255, 255, 255, 255}, "a part, in one colour");

    check(!verdot::read_png({}, problem) && !problem.empty(), "nothing is no picture");
    std::minstd_rand random(1);
    for (int i = 0; i < 3000; i++) {
        std::vector<std::byte> damaged = file;
        for (int n = 0; n < 1 + i % 4; n++) {
            damaged[random() % damaged.size()] = static_cast<std::byte>(random());
        }
        damaged.resize(i % 3 == 0 ? random() % damaged.size() : damaged.size());
        if (const auto read = verdot::read_png(damaged, problem)) {
            check(read->rgba.size() == static_cast<std::size_t>(read->width) * static_cast<std::size_t>(read->height) * 4, "a damaged one's size");
            if (read->rgba.size() < 1u << 20) {
                (void)verdot::for_screen(*read, 32, 24);
            }
        }
    }
    std::puts(failures == 0 ? "picture: ok" : "picture: failed");
    return failures == 0 ? 0 : 1;
}
