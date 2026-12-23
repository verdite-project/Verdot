// Pictures from mods' own files, and in the forms the games show them in. No state: any thread.
#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <optional>
#include <span>
#include <string>
#include <vector>

namespace verdot {

inline constexpr std::size_t kMostPictureBytes = std::size_t{64} << 20;
inline constexpr int kMostPictureSide = 8192;

struct Picture {
    int width = 0, height = 0;
    std::vector<std::uint8_t> rgba; // 4 bytes a pixel, rows from the top
};

// A PNG file; none when it is not one, or too large, and why
std::optional<Picture> read_png(std::span<const std::byte> file, std::string &problem);

// `width` * `height` pixels for a screen of 4:3, whatever shape its pixels are: what is over at the sides, or above and below, is cut off
Picture for_screen(const Picture &picture, int width, int height);

// As the PlayStation has pixels: 5 bits each of red, green and blue from the lowest, dithered. None is 0, which it does not draw
std::vector<std::uint16_t> in_15_bits(const Picture &picture);

struct Paletted {
    std::array<std::array<std::uint8_t, 4>, 256> palette{}; // red, green, blue, opacity, which is 255
    std::vector<std::uint8_t> pixels;
};
// Part of a picture in the 256 colours that fit it best, dithered. The part lies inside the picture.
Paletted in_256_colours(const Picture &picture, int left, int top, int width, int height);

} // namespace verdot
