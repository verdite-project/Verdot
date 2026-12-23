// Pictures from mods' own files, and in the forms the games show them in. No state: any thread.
#pragma once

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

// All of it, `width` * `height` pixels
Picture resized(const Picture &picture, int width, int height);

// As the PlayStation has pixels: 5 bits each of red, green and blue from the lowest, dithered. None is 0, which it does not draw
std::vector<std::uint16_t> in_15_bits(const Picture &picture);

} // namespace verdot
