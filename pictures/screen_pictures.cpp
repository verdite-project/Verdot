#include "screen_pictures.hpp"

#include <algorithm>
#include <cmath>

namespace verdot {

namespace {

constexpr int kMostSide = 2048;        // a picture as large as the screen has no more to show
constexpr std::size_t kKeptFiles = 96; // more than are shown at once, for those that take turns
constexpr double kScreenShape = 4.0 / 3.0;

int limited(int thousandths) {
    return std::clamp(thousandths, 0, kWholeScreen);
}

int share_of(int room, int thousandths) {
    return static_cast<int>(std::int64_t{room} * thousandths / kWholeScreen);
}

// `from` over `to`, both with their alpha
void blend(std::span<std::uint8_t, 4> to, std::span<const std::uint8_t, 4> from) {
    const unsigned over = from[3], under = to[3] * (255 - over) / 255, seen = over + under;
    if (over == 0) {
        return;
    }
    for (std::size_t c = 0; c < 3; c++) {
        to[c] = static_cast<std::uint8_t>((from[c] * over + to[c] * under + seen / 2) / seen);
    }
    to[3] = static_cast<std::uint8_t>(seen);
}

} // namespace

std::vector<ScreenPictures::Shown>::iterator ScreenPictures::find(std::string_view mod, std::string_view name) {
    return std::ranges::find_if(shown_, [&](const Shown &one) { return one.mod == mod && one.name == name; });
}

std::shared_ptr<ScreenPictures::File> ScreenPictures::file_named(const std::string &name, std::string &problem) {
    if (const auto at = std::ranges::find(files_, name, [](const auto &file) { return file->name; }); at != files_.end()) {
        std::rotate(at, at + 1, files_.end());
        return files_.back();
    }
    const auto bytes = read_(name);
    if (!bytes) {
        problem = "there is no such file";
        return nullptr;
    }
    auto picture = read_png(*bytes, problem);
    if (!picture) {
        return nullptr;
    }
    const int side = std::max(picture->width, picture->height);
    if (side > kMostSide) {
        picture = resized(*picture, std::max(1, picture->width * kMostSide / side), std::max(1, picture->height * kMostSide / side));
    }
    if (files_.size() >= kKeptFiles) {
        files_.erase(files_.begin()); // (one that is shown stays until it is not)
    }
    files_.push_back(std::make_shared<File>(File{name, std::move(*picture), {}}));
    return files_.back();
}

std::string ScreenPictures::show(std::string_view mod, std::string_view name, std::string_view file, PicturePlace place) {
    auto at = find(mod, name);
    if (at == shown_.end() && shown_.size() >= kMostOnScreen) {
        return std::to_string(kMostOnScreen) + " pictures are shown already";
    }
    const std::string whole_name = std::string(mod) + "/" + std::string(file);
    std::string problem;
    auto found = file_named(whole_name, problem);
    if (!found) {
        return "\"" + whole_name + "\": " + problem;
    }
    if (at == shown_.end()) {
        at = shown_.insert(at, Shown{std::string(mod), std::string(name), nullptr, {}});
    }
    at->file = std::move(found);
    at->place = {limited(place.across), limited(place.down), limited(place.height), limited(place.part)};
    change_++;
    return {};
}

void ScreenPictures::hide(std::string_view mod, std::string_view name) {
    if (const auto at = find(mod, name); at != shown_.end()) {
        shown_.erase(at);
        change_++;
    }
}

void ScreenPictures::clear() {
    shown_.clear();
    files_.clear();
    change_++;
}

std::optional<ScreenPictures::Placed> ScreenPictures::placed(std::size_t at, int width, int height) {
    if (at >= shown_.size() || width <= 0 || height <= 0) {
        return std::nullopt;
    }
    const auto &[mod, name, file, place] = shown_[at];
    const double pixel_shape = kScreenShape * height / width;
    const int high = static_cast<int>(std::lround(static_cast<double>(height) * place.height / kWholeScreen));
    const double wide_exactly = high * (static_cast<double>(file->whole.width) / file->whole.height) / pixel_shape;
    const int wide = static_cast<int>(std::lround(std::min(wide_exactly, 4.0 * width)));
    const int part = share_of(wide, place.part);
    if (high <= 0 || part <= 0) {
        return std::nullopt;
    }
    if (file->sized.width != wide || file->sized.height != high) {
        file->sized = resized(file->whole, wide, high);
    }
    return Placed{&file->sized, share_of(width - wide, place.across), share_of(height - high, place.down), part};
}

void ScreenPictures::draw(std::span<std::uint8_t> rgba, int width, int height) {
    for (std::size_t i = 0; i < shown_.size(); i++) {
        const auto one = placed(i, width, height);
        if (!one) {
            continue;
        }
        const std::span<const std::uint8_t> pixels = one->pixels->rgba;
        for (int y = std::max(0, one->top); y < std::min(height, one->top + one->pixels->height); y++) {
            for (int x = std::max(0, one->left); x < std::min(width, one->left + one->part); x++) {
                const auto to = (static_cast<std::size_t>(y) * static_cast<std::size_t>(width) + static_cast<std::size_t>(x)) * 4;
                const auto from = (static_cast<std::size_t>(y - one->top) * static_cast<std::size_t>(one->pixels->width) +
                    static_cast<std::size_t>(x - one->left)) * 4;
                blend(rgba.subspan(to).first<4>(), pixels.subspan(from).first<4>());
            }
        }
    }
}

} // namespace verdot
