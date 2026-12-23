#include "picture.hpp"

#include <algorithm>
#include <array>
#include <cmath>

namespace verdot {

namespace {

std::size_t index_of(const Picture &picture, int x, int y) {
    return (static_cast<std::size_t>(y) * static_cast<std::size_t>(picture.width) + static_cast<std::size_t>(x)) * 4;
}

// Which pixels of a row, or a column, one of the result covers, and how much of each
struct Cover {
    int first = 0;
    std::vector<float> shares;
};

std::vector<Cover> covers(double from, double length, int count, int limit) {
    std::vector<Cover> out(static_cast<std::size_t>(count));
    const double step = length / count;
    for (int i = 0; i < count; i++) {
        Cover &cover = out[static_cast<std::size_t>(i)];
        double start = from + i * step, end = start + step;
        if (step < 1.0) { // (enlarged: between the two nearest)
            start = start + step / 2 - 0.5;
            end = start + 1.0;
        }
        const int first = static_cast<int>(std::floor(start)), last = static_cast<int>(std::ceil(end));
        cover.first = std::clamp(first, 0, limit - 1);
        for (int at = first; at < last; at++) {
            const auto share = static_cast<float>((std::min(end, at + 1.0) - std::max(start, static_cast<double>(at))) / (end - start));
            const auto place = static_cast<std::size_t>(std::clamp(at, 0, limit - 1) - cover.first);
            cover.shares.resize(std::max(cover.shares.size(), place + 1));
            cover.shares[place] += share;
        }
    }
    return out;
}

} // namespace

namespace {

// The means of what each row and column covers; a see-through pixel's colour counts as little as it is seen
Picture means(const Picture &picture, const std::vector<Cover> &across, const std::vector<Cover> &down) {
    Picture out{static_cast<int>(across.size()), static_cast<int>(down.size()), {}};
    out.rgba.reserve(across.size() * down.size() * 4);
    for (const Cover &row : down) {
        for (const Cover &column : across) {
            std::array<float, 4> sum{}; // (the colours times how much they are seen)
            for (std::size_t y = 0; y < row.shares.size(); y++) {
                for (std::size_t x = 0; x < column.shares.size(); x++) {
                    const std::size_t at = index_of(picture, column.first + static_cast<int>(x), row.first + static_cast<int>(y));
                    const float seen = static_cast<float>(picture.rgba[at + 3]) * row.shares[y] * column.shares[x];
                    for (std::size_t c = 0; c < 3; c++) {
                        sum[c] += static_cast<float>(picture.rgba[at + c]) * seen;
                    }
                    sum[3] += seen;
                }
            }
            for (std::size_t c = 0; c < 4; c++) {
                const float value = c == 3 || sum[3] <= 0.0F ? sum[c] : sum[c] / sum[3];
                out.rgba.push_back(static_cast<std::uint8_t>(std::clamp(std::lround(value), 0L, 255L)));
            }
        }
    }
    return out;
}

} // namespace

Picture for_screen(const Picture &picture, int width, int height) {
    if (picture.width <= 0 || picture.height <= 0 || width <= 0 || height <= 0) {
        return {};
    }
    const double shown_width = std::min<double>(picture.width, picture.height * 4.0 / 3.0), shown_height = shown_width * 3.0 / 4.0;
    return means(picture, covers((picture.width - shown_width) / 2, shown_width, width, picture.width),
        covers((picture.height - shown_height) / 2, shown_height, height, picture.height));
}

Picture resized(const Picture &picture, int width, int height) {
    if (picture.width <= 0 || picture.height <= 0 || width <= 0 || height <= 0) {
        return {};
    }
    return means(picture, covers(0, picture.width, width, picture.width), covers(0, picture.height, height, picture.height));
}

std::vector<std::uint16_t> in_15_bits(const Picture &picture) {
    static constexpr std::array<int, 16> kPattern{0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5}; // (sixteenths of a step)
    std::vector<std::uint16_t> out;
    out.reserve(picture.rgba.size() / 4);
    for (int y = 0; y < picture.height; y++) {
        for (int x = 0; x < picture.width; x++) {
            const int nudge = kPattern[static_cast<std::size_t>(y % 4 * 4 + x % 4)];
            unsigned pixel = 0;
            for (std::size_t c = 0; c < 3; c++) {
                const int level = (picture.rgba[index_of(picture, x, y) + c] * 31 * 16 / 255 + nudge) / 16;
                pixel |= static_cast<unsigned>(level) << 5 * c;
            }
            out.push_back(static_cast<std::uint16_t>(pixel == 0 ? 1U << 10 : pixel)); // (the darkest blue)
        }
    }
    return out;
}

} // namespace verdot
