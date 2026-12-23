#include "file_sounds.hpp"

#include "recording.hpp"

#include <algorithm>
#include <cmath>
#include <numbers>
#include <utility>

namespace verdot {
namespace {

constexpr float kRampSeconds = 0.01F; // a change of loudness takes so long, so that it is no click
constexpr std::size_t kReadAtOnce = 1024;

float toward(float now, float wanted, float step) {
    return now < wanted ? std::min(now + step, wanted) : std::max(now - step, wanted);
}

// Between b and c, t of the way
float cubic(float a, float b, float c, float d, float t) {
    return b + 0.5F * t * (c - a + t * (2.0F * a - 5.0F * b + 4.0F * c - d + t * (3.0F * (b - c) + d - a)));
}

enum class Repeats : std::uint8_t { never, for_ever };

// A recording at another rate, frame by frame
class Player {
public:
    Player(std::unique_ptr<Recording> recording, Repeats repeats, int rate_hz)
        : recording_(std::move(recording)), repeats_(repeats), step_(static_cast<double>(recording_->rate_hz()) / rate_hz) {
        around_ = {Frame{}, read_one(), read_one(), read_one()};
    }

    bool is_over() const { return over_ > 2; } // (the last frames have been passed)

    Frame next() {
        const auto t = static_cast<float>(part_);
        Frame out{};
        for (std::size_t ear = 0; ear < out.size(); ear++) {
            out[ear] = cubic(around_[0][ear], around_[1][ear], around_[2][ear], around_[3][ear], t);
        }
        for (part_ += step_; part_ >= 1.0 && !is_over(); part_ -= 1.0) {
            around_ = {around_[1], around_[2], around_[3], read_one()};
        }
        return out;
    }

private:
    Frame read_one() {
        if (taken_ == read_.size() && !read_more()) {
            over_++;
            return Frame{};
        }
        return read_[taken_++];
    }

    bool read_more() {
        taken_ = 0;
        if (repeats_ == Repeats::for_ever && at_ >= recording_->loop_end() && !go_back()) {
            read_.clear();
            return false;
        }
        if (read_piece()) {
            return true;
        }
        // (a file may end before it said it would)
        return repeats_ == Repeats::for_ever && at_ > recording_->loop_start() && go_back() && read_piece();
    }

    bool read_piece() {
        const std::int64_t left = repeats_ == Repeats::for_ever ? recording_->loop_end() - at_ : static_cast<std::int64_t>(kReadAtOnce);
        read_.resize(static_cast<std::size_t>(std::clamp<std::int64_t>(left, 0, kReadAtOnce)));
        read_.resize(recording_->read(read_));
        at_ += static_cast<std::int64_t>(read_.size());
        return !read_.empty();
    }

    bool go_back() {
        at_ = recording_->loop_start();
        return recording_->go_to(at_);
    }

    std::unique_ptr<Recording> recording_;
    Repeats repeats_;
    double step_, part_ = 0.0;      // frames of the file for one of the game's; how far between around_[1] and [2]
    std::array<Frame, 4> around_{}; // the frame heard is between the two in the middle
    std::vector<Frame> read_;
    std::size_t taken_ = 0;
    std::int64_t at_ = 0; // the file's frame after read_
    int over_ = 0;        // frames asked for after the end
};

std::unique_ptr<Recording> open_checked(std::vector<std::byte> file, std::string &problem) {
    problem.clear();
    if (file.size() > kMostSoundBytes) {
        problem = "it is larger than 64 MB";
        return nullptr;
    }
    return Recording::open(std::move(file), problem);
}

void add(std::int16_t &sample, float value) {
    sample = static_cast<std::int16_t>(std::clamp(std::lround(static_cast<float>(sample) + value * 32767.0F), -32768L, 32767L));
}

} // namespace

Loudness heard_from(Place from, const Listener &listener, float reach_m, float loudness) {
    constexpr float kFullWithin = 0.1F; // of the reach
    constexpr float kFarEar = 0.7F;     // how much less the ear on the other side hears
    const float x = from.x - listener.at.x, y = from.y - listener.at.y, z = from.z - listener.at.z;
    const float distance = std::hypot(x, y, z);
    if (!(distance < reach_m)) { // (also for what is no number)
        return {0.0F, 0.0F};
    }
    const float near = reach_m * kFullWithin;
    const float left_over = distance <= near ? 1.0F : 1.0F - (distance - near) / (reach_m - near);
    const float heading = listener.heading_degrees * std::numbers::pi_v<float> / 180.0F;
    const float to_the_right = (x * std::cos(heading) - z * std::sin(heading)) / std::max(distance, 1.0F); // -1 to 1; less close by
    const float level = loudness * left_over * left_over;
    return {level * (1.0F - kFarEar * std::max(0.0F, to_the_right)), level * (1.0F - kFarEar * std::max(0.0F, -to_the_right))};
}

struct FileSounds::Voice {
    int number;
    Player player;
    Loudness now, wanted;
    bool is_new = true; // nothing of it has been heard: its loudness is what it is told, at once
};

struct FileSounds::Music {
    Player player;
    float loudness;
    float now, wanted, step; // the fade: 0 to 1, and how much a frame
};

FileSounds::FileSounds(int rate_hz) : rate_hz_(rate_hz) {}
FileSounds::~FileSounds() = default;

int FileSounds::play(std::vector<std::byte> file, Loudness loudness, std::string &problem) {
    if (sounds_.size() >= static_cast<std::size_t>(kMostSoundsAtOnce)) {
        problem = "too many sounds are heard at once";
        return 0;
    }
    std::unique_ptr<Recording> recording = open_checked(std::move(file), problem);
    if (recording == nullptr) {
        return 0;
    }
    last_number_ = last_number_ == INT32_MAX ? 1 : last_number_ + 1;
    sounds_.push_back({last_number_, Player(std::move(recording), Repeats::never, rate_hz_), loudness, loudness});
    return last_number_;
}

bool FileSounds::play_music(std::vector<std::byte> file, float loudness, float fade_s, std::string &problem) {
    std::unique_ptr<Recording> recording = open_checked(std::move(file), problem);
    if (recording == nullptr) {
        return false;
    }
    stop_music(fade_s);
    const float step = 1.0F / std::max(1.0F, std::max(fade_s, kRampSeconds) * static_cast<float>(rate_hz_));
    music_.push_back({Player(std::move(recording), Repeats::for_ever, rate_hz_), loudness, 0.0F, 1.0F, step});
    return true;
}

void FileSounds::set_loudness(int sound, Loudness loudness) {
    for (Voice &voice : sounds_) {
        if (voice.number == sound) {
            voice.wanted = loudness;
            voice.now = voice.is_new ? loudness : voice.now;
        }
    }
}

void FileSounds::stop(int sound) {
    std::erase_if(sounds_, [sound](const Voice &voice) { return voice.number == sound; });
}

bool FileSounds::is_heard(int sound) const {
    return std::ranges::any_of(sounds_, [sound](const Voice &voice) { return voice.number == sound; });
}

void FileSounds::stop_music(float fade_s) {
    constexpr std::size_t kMostFading = 3;
    for (Music &music : music_) {
        music.wanted = 0.0F;
        music.step = 1.0F / std::max(1.0F, std::max(fade_s, kRampSeconds) * static_cast<float>(rate_hz_));
    }
    if (music_.size() > kMostFading) {
        music_.erase(music_.begin(), music_.end() - kMostFading);
    }
}

bool FileSounds::is_music_heard() const {
    return !music_.empty() && music_.back().wanted > 0.0F;
}

void FileSounds::stop_all() {
    sounds_.clear();
    music_.clear();
}

void FileSounds::mix(std::span<std::int16_t> samples, float sounds_volume, float music_volume) {
    const float ramp = 1.0F / (kRampSeconds * static_cast<float>(rate_hz_));
    for (Voice &voice : sounds_) {
        voice.is_new = voice.is_new && samples.empty();
        for (std::size_t i = 0; i + 1 < samples.size() && !voice.player.is_over(); i += 2) {
            const Frame frame = voice.player.next();
            voice.now = {toward(voice.now.left, voice.wanted.left, ramp), toward(voice.now.right, voice.wanted.right, ramp)};
            add(samples[i], frame[0] * voice.now.left * sounds_volume);
            add(samples[i + 1], frame[1] * voice.now.right * sounds_volume);
        }
    }
    for (Music &music : music_) {
        for (std::size_t i = 0; i + 1 < samples.size() && !music.player.is_over(); i += 2) {
            const Frame frame = music.player.next();
            music.now = toward(music.now, music.wanted, music.step);
            add(samples[i], frame[0] * music.now * music.loudness * music_volume);
            add(samples[i + 1], frame[1] * music.now * music.loudness * music_volume);
        }
    }
    std::erase_if(sounds_, [](const Voice &voice) { return voice.player.is_over(); });
    std::erase_if(music_, [](const Music &music) { return music.player.is_over() || (music.wanted <= 0.0F && music.now <= 0.0F); });
}

} // namespace verdot
