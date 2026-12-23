#include "picture.hpp"

#include <memory>

#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_STATIC
#define STBI_ONLY_PNG
#define STBI_NO_STDIO
#define STBI_NO_LINEAR
#define STBI_MAX_DIMENSIONS 8192
#if defined(__GNUC__)
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wall"
#pragma GCC diagnostic ignored "-Wextra"
#pragma GCC diagnostic ignored "-Wshadow"
#pragma GCC diagnostic ignored "-Wunused-function"
#endif
#include "third_party/stb_image.h"
#if defined(__GNUC__)
#pragma GCC diagnostic pop
#endif

namespace verdot {

static_assert(STBI_MAX_DIMENSIONS == kMostPictureSide);

std::optional<Picture> read_png(std::span<const std::byte> file, std::string &problem) {
    if (file.size() > kMostPictureBytes) {
        problem = "it is too large";
        return std::nullopt;
    }
    Picture out;
    int channels = 0;
    const std::unique_ptr<stbi_uc, void (*)(void *)> pixels(
        stbi_load_from_memory(reinterpret_cast<const stbi_uc *>(file.data()), static_cast<int>(file.size()), &out.width, &out.height, &channels, 4),
        stbi_image_free);
    if (!pixels) {
        problem = "it is not a PNG picture, or too large";
        return std::nullopt;
    }
    out.rgba.assign(pixels.get(), pixels.get() + static_cast<std::size_t>(out.width) * static_cast<std::size_t>(out.height) * 4);
    return out;
}

} // namespace verdot
