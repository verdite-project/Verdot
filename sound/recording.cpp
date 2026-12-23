#include "recording.hpp"

#include <algorithm>
#include <charconv>
#include <cstdio>
#include <cstring>
#include <optional>
#include <string_view>

#include <vorbis/vorbisfile.h>

namespace verdot {
namespace {

constexpr int kLeastRate = 4000, kMostRate = 192000;

bool starts_with(std::span<const std::byte> bytes, std::string_view text) {
    return bytes.size() >= text.size() && std::memcmp(bytes.data(), text.data(), text.size()) == 0;
}

std::uint32_t little_endian(std::span<const std::byte> bytes) {
    std::uint32_t out = 0;
    for (std::size_t i = 0; i < bytes.size(); i++) {
        out |= std::to_integer<std::uint32_t>(bytes[i]) << (8 * i);
    }
    return out;
}

// ---- .wav ----------------------------------------------------------------------------------------------------------

struct WavFormat {
    int channels = 0, rate_hz = 0;
    std::size_t sample_bytes = 0;
};

class WavRecording final : public Recording {
public:
    // `at` and `size` of its samples in the file, whole frames
    WavRecording(std::vector<std::byte> file, const WavFormat &format, std::size_t at, std::size_t size)
        : file_(std::move(file)), format_(format), samples_(std::span<const std::byte>(file_).subspan(at, size)),
          frame_bytes_(format.sample_bytes * static_cast<std::size_t>(format.channels)) {
        set_loop(0, frame_count());
    }

    int rate_hz() const override { return format_.rate_hz; }
    std::int64_t frame_count() const override { return static_cast<std::int64_t>(samples_.size() / frame_bytes_); }

    std::size_t read(std::span<Frame> frames) override {
        const std::size_t count = std::min(frames.size(), (samples_.size() - at_) / frame_bytes_);
        for (Frame &frame : frames.first(count)) {
            frame[0] = sample(at_);
            frame[1] = format_.channels == 2 ? sample(at_ + format_.sample_bytes) : frame[0];
            at_ += frame_bytes_;
        }
        return count;
    }

    bool go_to(std::int64_t frame) override {
        if (frame < 0 || frame > frame_count()) {
            return false;
        }
        at_ = static_cast<std::size_t>(frame) * frame_bytes_;
        return true;
    }

private:
    float sample(std::size_t at) const {
        const std::uint32_t value = little_endian(samples_.subspan(at, format_.sample_bytes));
        if (format_.sample_bytes == 1) {
            return (static_cast<float>(value) - 128.0F) / 128.0F; // (8 bits have no sign)
        }
        const auto shift = static_cast<unsigned>(32 - 8 * format_.sample_bytes);
        return static_cast<float>(static_cast<std::int32_t>(value << shift)) / 2147483648.0F;
    }

    std::vector<std::byte> file_;
    WavFormat format_;
    std::span<const std::byte> samples_;
    std::size_t frame_bytes_;
    std::size_t at_ = 0;
};

std::optional<WavFormat> wav_format(std::span<const std::byte> chunk) {
    constexpr std::uint32_t kPcm = 1, kExtensible = 0xFFFE;
    if (chunk.size() < 16) {
        return std::nullopt;
    }
    std::uint32_t kind = little_endian(chunk.subspan(0, 2));
    if (kind == kExtensible && chunk.size() >= 26) {
        kind = little_endian(chunk.subspan(24, 2));
    }
    const std::uint32_t channels = little_endian(chunk.subspan(2, 2)), rate = little_endian(chunk.subspan(4, 4)),
                        bits = little_endian(chunk.subspan(14, 2));
    if (kind != kPcm || channels < 1 || channels > 2 || rate < kLeastRate || rate > kMostRate || (bits != 8 && bits != 16 && bits != 24)) {
        return std::nullopt;
    }
    return WavFormat{static_cast<int>(channels), static_cast<int>(rate), bits / 8};
}

std::unique_ptr<Recording> open_wav(std::vector<std::byte> file, std::string &problem) {
    constexpr std::size_t kHeader = 12, kChunkHeader = 8;
    const std::span<const std::byte> all(file);
    std::optional<WavFormat> format;
    std::size_t at = kHeader;
    while (all.size() >= kChunkHeader && at <= all.size() - kChunkHeader) {
        const std::size_t from = at + kChunkHeader;
        const std::size_t size = std::min<std::size_t>(little_endian(all.subspan(at + 4, 4)), all.size() - from);
        if (starts_with(all.subspan(at), "fmt ")) {
            format = wav_format(all.subspan(from, size));
            if (!format) {
                problem = "a .wav has PCM samples of 8, 16 or 24 bits in one or two channels";
                return nullptr;
            }
        } else if (starts_with(all.subspan(at), "data") && format) {
            const std::size_t frame = format->sample_bytes * static_cast<std::size_t>(format->channels);
            if (size < frame) {
                break;
            }
            return std::make_unique<WavRecording>(std::move(file), *format, from, size / frame * frame);
        }
        at = from + size + size % 2; // (at most the file's size + 1)
    }
    problem = "there is no sound in it";
    return nullptr;
}

// ---- .ogg ----------------------------------------------------------------------------------------------------------

class OggRecording final : public Recording {
public:
    explicit OggRecording(std::vector<std::byte> file) : file_(std::move(file)) {}
    ~OggRecording() override {
        if (is_open_) {
            ov_clear(&vorbis_);
        }
    }

    // What is wrong with it, "" nothing
    std::string open() {
        constexpr ov_callbacks kFromMemory = {read_bytes, seek_bytes, nullptr, tell_bytes};
        if (ov_open_callbacks(this, &vorbis_, nullptr, 0, kFromMemory) != 0) {
            return "it is no Ogg Vorbis file (Opus and FLAC are not played)";
        }
        is_open_ = true;
        const vorbis_info *info = ov_info(&vorbis_, -1);
        if (ov_streams(&vorbis_) != 1 || info == nullptr || info->channels < 1 || info->channels > 2 || info->rate < kLeastRate ||
            info->rate > kMostRate || ov_pcm_total(&vorbis_, -1) < 1) {
            return "an .ogg has one piece of sound, in one or two channels";
        }
        channels_ = info->channels;
        rate_hz_ = static_cast<int>(info->rate);
        frame_count_ = ov_pcm_total(&vorbis_, -1);
        const std::int64_t start = comment("LOOPSTART").value_or(0);
        const std::optional<std::int64_t> length = comment("LOOPLENGTH");
        set_loop(start, length && *length <= frame_count() ? start + *length : frame_count());
        return "";
    }

    int rate_hz() const override { return rate_hz_; }
    std::int64_t frame_count() const override { return frame_count_; }

    std::size_t read(std::span<Frame> frames) override {
        constexpr int kMostHoles = 64; // broken places passed over in one go
        for (int holes = 0; holes < kMostHoles; holes++) {
            float **channels = nullptr;
            int piece = 0;
            const long count = ov_read_float(&vorbis_, &channels, static_cast<int>(std::min<std::size_t>(frames.size(), 4096)), &piece);
            if (count == OV_HOLE) {
                continue;
            }
            for (long i = 0; i < count; i++) {
                frames[static_cast<std::size_t>(i)] = {channels[0][i], channels[channels_ - 1][i]};
            }
            return count > 0 ? static_cast<std::size_t>(count) : 0;
        }
        return 0;
    }

    bool go_to(std::int64_t frame) override { return ov_pcm_seek(&vorbis_, frame) == 0; }

private:
    std::optional<std::int64_t> comment(const char *name) {
        const char *text = vorbis_comment_query(ov_comment(&vorbis_, -1), name, 0);
        std::int64_t value = 0;
        if (text == nullptr) {
            return std::nullopt;
        }
        const auto [end, wrong] = std::from_chars(text, text + std::strlen(text), value);
        return wrong == std::errc() && value >= 0 ? std::optional(value) : std::nullopt;
    }

    static std::size_t read_bytes(void *to, std::size_t size, std::size_t count, void *from) {
        auto &self = *static_cast<OggRecording *>(from);
        const std::size_t whole = size == 0 ? 0 : std::min(count, (self.file_.size() - self.at_) / size);
        if (whole > 0) {
            std::memcpy(to, self.file_.data() + self.at_, whole * size);
            self.at_ += whole * size;
        }
        return whole;
    }

    static int seek_bytes(void *from, ogg_int64_t offset, int whence) {
        auto &self = *static_cast<OggRecording *>(from);
        const auto size = static_cast<ogg_int64_t>(self.file_.size());
        const ogg_int64_t base = whence == SEEK_SET ? 0 : whence == SEEK_CUR ? static_cast<ogg_int64_t>(self.at_) : size;
        if (offset < -base || offset > size - base) {
            return -1;
        }
        self.at_ = static_cast<std::size_t>(base + offset);
        return 0;
    }

    static long tell_bytes(void *from) { return static_cast<long>(static_cast<OggRecording *>(from)->at_); }

    std::vector<std::byte> file_;
    std::size_t at_ = 0;
    OggVorbis_File vorbis_{};
    bool is_open_ = false;
    int channels_ = 1, rate_hz_ = 0;
    std::int64_t frame_count_ = 0;
};

} // namespace

void Recording::set_loop(std::int64_t start, std::int64_t end) {
    const bool good = start >= 0 && start < end && end <= frame_count();
    loop_start_ = good ? start : 0;
    loop_end_ = good ? end : frame_count();
}

std::unique_ptr<Recording> Recording::open(std::vector<std::byte> file, std::string &problem) {
    if (starts_with(file, "RIFF") && file.size() >= 12 && starts_with(std::span<const std::byte>(file).subspan(8), "WAVE")) {
        return open_wav(std::move(file), problem);
    }
    if (starts_with(file, "OggS")) {
        auto ogg = std::make_unique<OggRecording>(std::move(file));
        problem = ogg->open();
        return problem.empty() ? std::move(ogg) : nullptr;
    }
    problem = "it is neither an .ogg nor a .wav";
    return nullptr;
}

} // namespace verdot
