#include "picture.hpp"

#include <algorithm>
#include <cmath>

namespace verdot {

namespace {

using Colour = std::array<std::uint8_t, 3>;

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

// Colours that lie in a box of the colour space, to be cut in two (Heckbert's median cut)
struct Box {
    std::size_t first, count;
    int widest = 0; // its longest side: which colour
    int length = 0;
};

Box measured(std::span<const Colour> colours, std::size_t first, std::size_t count) {
    Box box{first, count};
    for (std::size_t c = 0; c < 3; c++) {
        const auto [low, high] = std::ranges::minmax_element(colours.subspan(first, count), {}, [c](const Colour &colour) { return colour[c]; });
        if ((*high)[c] - (*low)[c] > box.length) {
            box.length = (*high)[c] - (*low)[c];
            box.widest = static_cast<int>(c);
        }
    }
    return box;
}

std::vector<Colour> best_colours(std::vector<Colour> colours, std::size_t most) {
    std::vector<Box> boxes{measured(colours, 0, colours.size())};
    while (boxes.size() < most) {
        const auto cut = std::ranges::max_element(boxes, {}, [](const Box &box) { return static_cast<double>(box.length) * std::sqrt(static_cast<double>(box.count)); });
        if (cut->length == 0) {
            break;
        }
        const Box box = *cut;
        const auto by = static_cast<std::size_t>(box.widest);
        const auto begin = colours.begin() + static_cast<std::ptrdiff_t>(box.first);
        const std::size_t half = box.count / 2;
        std::nth_element(begin, begin + static_cast<std::ptrdiff_t>(half), begin + static_cast<std::ptrdiff_t>(box.count),
                         [by](const Colour &a, const Colour &b) { return a[by] < b[by]; });
        *cut = measured(colours, box.first, half);
        boxes.push_back(measured(colours, box.first + half, box.count - half));
    }
    std::vector<Colour> out;
    for (const Box &box : boxes) {
        std::array<double, 3> sum{};
        for (const Colour &colour : std::span(colours).subspan(box.first, box.count)) {
            for (std::size_t c = 0; c < 3; c++) {
                sum[c] += colour[c];
            }
        }
        Colour &mean = out.emplace_back();
        for (std::size_t c = 0; c < 3; c++) {
            mean[c] = static_cast<std::uint8_t>(std::lround(sum[c] / static_cast<double>(box.count)));
        }
    }
    return out;
}

// The nearest of some colours; what was asked before is remembered, to 6 bits
class Nearest {
public:
    explicit Nearest(std::span<const Colour> colours) : colours_(colours), known_(std::size_t{1} << 18, -1) {}

    std::uint8_t of(const std::array<float, 3> &wanted) {
        std::array<int, 3> at{};
        for (std::size_t c = 0; c < 3; c++) {
            at[c] = std::clamp(static_cast<int>(wanted[c]), 0, 255) >> 2;
        }
        int &known = known_[static_cast<std::size_t>(at[0] << 12 | at[1] << 6 | at[2])];
        if (known < 0) {
            known = static_cast<int>(std::ranges::min_element(colours_, {}, [&at](const Colour &colour) {
                                         int far = 0;
                                         for (std::size_t c = 0; c < 3; c++) {
                                             const int off = colour[c] - (at[c] * 4 + 2);
                                             far += off * off;
                                         }
                                         return far;
                                     }) -
                                     colours_.begin());
        }
        return static_cast<std::uint8_t>(known);
    }

private:
    std::span<const Colour> colours_;
    std::vector<int> known_;
};

} // namespace

Picture for_screen(const Picture &picture, int width, int height) {
    if (picture.width <= 0 || picture.height <= 0) {
        return {};
    }
    const double shown_width = std::min<double>(picture.width, picture.height * 4.0 / 3.0), shown_height = shown_width * 3.0 / 4.0;
    const auto across = covers((picture.width - shown_width) / 2, shown_width, width, picture.width);
    const auto down = covers((picture.height - shown_height) / 2, shown_height, height, picture.height);
    Picture out{width, height, {}};
    out.rgba.reserve(static_cast<std::size_t>(width) * static_cast<std::size_t>(height) * 4);
    for (const Cover &row : down) {
        for (const Cover &column : across) {
            std::array<float, 4> sum{};
            for (std::size_t y = 0; y < row.shares.size(); y++) {
                for (std::size_t x = 0; x < column.shares.size(); x++) {
                    const std::size_t at = index_of(picture, column.first + static_cast<int>(x), row.first + static_cast<int>(y));
                    for (std::size_t c = 0; c < 4; c++) {
                        sum[c] += static_cast<float>(picture.rgba[at + c]) * row.shares[y] * column.shares[x];
                    }
                }
            }
            for (const float value : sum) {
                out.rgba.push_back(static_cast<std::uint8_t>(std::clamp(std::lround(value), 0L, 255L)));
            }
        }
    }
    return out;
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

Paletted in_256_colours(const Picture &picture, int left, int top, int width, int height) {
    std::vector<Colour> colours;
    for (int y = top; y < top + height; y++) {
        for (int x = left; x < left + width; x++) {
            const std::size_t at = index_of(picture, x, y);
            colours.push_back({picture.rgba[at], picture.rgba[at + 1], picture.rgba[at + 2]});
        }
    }
    Paletted out;
    if (colours.empty()) {
        return out;
    }
    const std::vector<Colour> chosen = best_colours(colours, out.palette.size());
    for (std::size_t i = 0; i < out.palette.size(); i++) {
        const Colour &colour = chosen[std::min(i, chosen.size() - 1)];
        out.palette[i] = {colour[0], colour[1], colour[2], 255};
    }
    // Floyd and Steinberg's: what a pixel is off by goes to those after it
    Nearest nearest(chosen);
    const auto columns = static_cast<std::size_t>(width);
    std::vector<std::array<float, 3>> here(columns + 2), below(columns + 2);
    for (std::size_t y = 0; y < static_cast<std::size_t>(height); y++) {
        for (std::size_t x = 0; x < columns; x++) {
            std::array<float, 3> wanted{};
            for (std::size_t c = 0; c < 3; c++) {
                wanted[c] = static_cast<float>(colours[y * columns + x][c]) + here[x + 1][c];
            }
            const std::uint8_t number = nearest.of(wanted);
            out.pixels.push_back(number);
            for (std::size_t c = 0; c < 3; c++) {
                const float off = std::clamp(wanted[c], 0.0F, 255.0F) - static_cast<float>(chosen[number][c]);
                here[x + 2][c] += off * 7 / 16;
                below[x][c] += off * 3 / 16;
                below[x + 1][c] += off * 5 / 16;
                below[x + 2][c] += off * 1 / 16;
            }
        }
        std::swap(here, below);
        std::ranges::fill(below, std::array<float, 3>{});
    }
    return out;
}

} // namespace verdot
