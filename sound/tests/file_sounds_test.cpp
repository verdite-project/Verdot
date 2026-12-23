// The sounds of mods' files as they are heard: loudness, rates, loops, fades, and files that are broken
#include "file_sounds.hpp"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <iterator>
#include <numbers>
#include <random>
#include <string_view>

namespace {

constexpr int kRate = 48000;
constexpr std::size_t kPiece = 1474; // samples asked for in one go
int failures = 0;

void check(bool good, const char *what) {
    if (!good) {
        std::printf("FAIL %s\n", what);
        failures++;
    }
}

struct WavShape {
    int channels = 1, rate = kRate, bits = 16, kind = 1;
};

std::vector<std::byte> wav(const std::vector<std::int32_t> &samples, WavShape shape = {}) {
    std::vector<std::byte> out;
    const auto put = [&out](std::uint32_t value, int bytes) {
        for (int i = 0; i < bytes; i++) {
            out.push_back(static_cast<std::byte>(value >> (8 * i)));
        }
    };
    const auto name = [&out](std::string_view text) {
        for (const char letter : text) {
            out.push_back(static_cast<std::byte>(letter));
        }
    };
    const int size = shape.bits / 8;
    name("RIFF"), put(0, 4), name("WAVE"), name("LIST"), put(3, 4), put(0, 4); // (an odd chunk, and the byte that evens it)
    name("fmt "), put(16, 4), put(static_cast<std::uint32_t>(shape.kind), 2), put(static_cast<std::uint32_t>(shape.channels), 2);
    put(static_cast<std::uint32_t>(shape.rate), 4), put(0, 4), put(0, 2), put(static_cast<std::uint32_t>(shape.bits), 2);
    name("data"), put(static_cast<std::uint32_t>(samples.size()) * static_cast<std::uint32_t>(size), 4);
    for (const std::int32_t sample : samples) {
        put(static_cast<std::uint32_t>(sample), size);
    }
    return out;
}

std::vector<std::int16_t> heard(verdot::FileSounds &sounds, std::size_t frames, float sounds_volume = 1.0F, float music_volume = 1.0F) {
    std::vector<std::int16_t> out(frames * 2);
    for (std::size_t at = 0; at < out.size(); at += kPiece) { // (a piece at a time, as a game asks)
        sounds.mix(std::span(out).subspan(at, std::min<std::size_t>(out.size() - at, kPiece)), sounds_volume, music_volume);
    }
    return out;
}

int loudest(std::span<const std::int16_t> samples) {
    int out = 0;
    for (const std::int16_t sample : samples) {
        out = std::max(out, std::abs(static_cast<int>(sample)));
    }
    return out;
}

int left(const std::vector<std::int16_t> &out, std::size_t frame) {
    return out.at(frame * 2);
}

int right(const std::vector<std::int16_t> &out, std::size_t frame) {
    return out.at(frame * 2 + 1);
}

std::span<const std::int16_t> from(const std::vector<std::int16_t> &out, std::size_t frame) {
    return std::span(out).subspan(frame * 2);
}

bool near(int a, int b, int by = 2) {
    return std::abs(a - b) <= by;
}

void a_sound() {
    verdot::FileSounds sounds(kRate);
    std::string problem;
    const int number = sounds.play(wav(std::vector<std::int32_t>(1000, 8000)), {1.0F, 0.5F}, problem);
    check(number > 0 && problem.empty() && sounds.is_heard(number), "a .wav is played");
    const auto out = heard(sounds, 2000);
    check(near(out[1000], 8000) && near(out[1001], 4000), "each ear has its loudness");
    check(near(left(out, 990), 8000) && loudest(from(out, 1005)) == 0 && !sounds.is_heard(number), "it ends when the file does");

    std::vector<std::int16_t> full(200, 32000);
    sounds.play(wav(std::vector<std::int32_t>(1000, 30000)), {}, problem);
    sounds.mix(full, 1.0F, 1.0F);
    check(full[100] == 32767, "what is too loud is kept to the most there is");
    sounds.stop_all();
    sounds.play(wav(std::vector<std::int32_t>(1000, 8000)), {}, problem);
    check(near(heard(sounds, 500, 0.25F)[600], 2000), "the player's volume");
}

void shapes() {
    std::string problem;
    const auto at_50 = [&problem](std::vector<std::byte> file) {
        verdot::FileSounds sounds(kRate);
        sounds.play(std::move(file), {}, problem);
        const auto out = heard(sounds, 100);
        return std::pair(out[100], out[101]);
    };
    const auto eight = at_50(wav(std::vector<std::int32_t>(200, 192), {1, kRate, 8}));
    check(near(eight.first, 16384), "8 bits");
    const auto many = at_50(wav(std::vector<std::int32_t>(200, -(1 << 21)), {1, kRate, 24}));
    check(near(many.first, -8192), "24 bits");
    std::vector<std::int32_t> two;
    two.reserve(400);
    for (int i = 0; i < 200; i++) {
        two.push_back(1000), two.push_back(-3000);
    }
    const auto both = at_50(wav(two, {2, kRate, 16}));
    check(near(both.first, 1000) && near(both.second, -3000), "two channels");
}

void another_rate() {
    verdot::FileSounds sounds(kRate);
    std::string problem;
    std::vector<std::int32_t> tone;
    tone.reserve(12000);
    for (int i = 0; i < 12000; i++) {
        tone.push_back(static_cast<std::int32_t>(std::lround(10000.0 * std::sin(2.0 * std::numbers::pi * 300.0 * i / 24000.0))));
    }
    sounds.play(wav(tone, {1, 24000, 16}), {}, problem);
    const auto out = heard(sounds, 30000);
    int wrong = 0;
    for (std::size_t i = 600; i < 23000; i++) {
        wrong += near(left(out, i), static_cast<int>(std::lround(10000.0 * std::sin(2.0 * std::numbers::pi * 300.0 * static_cast<double>(i) / kRate))), 20) ? 0 : 1;
    }
    check(wrong == 0 && near(left(out, 24010), 0), "a file of another rate has its own pitch and length");
}

void music() {
    verdot::FileSounds sounds(kRate);
    std::string problem;
    check(!sounds.is_music_heard() && sounds.play_music(wav(std::vector<std::int32_t>(700, 6000)), 1.0F, 0.0F, problem), "music is played");
    auto out = heard(sounds, 5000);
    check(near(left(out, 4000), 6000) && near(left(out, 700), 6000) && sounds.is_music_heard(), "it goes on over and over, with no gap");
    check(near(heard(sounds, 100, 1.0F, 0.5F)[100], 3000), "the player's volume of music");
    check(!sounds.play_music({}, 1.0F, 0.0F, problem) && !problem.empty() && sounds.is_music_heard(), "a broken file leaves the music as it was");
    sounds.play_music(wav(std::vector<std::int32_t>(700, 2000)), 1.0F, 0.1F, problem);
    out = heard(sounds, 6000);
    check(near(left(out, 2400), 4000, 20) && near(left(out, 5500), 2000), "another follows it, one fading into the other");
    sounds.stop_music(0.1F);
    check(!sounds.is_music_heard(), "music that is ending is not heard any more");
    out = heard(sounds, 6000);
    check(near(left(out, 2400), 1000, 20) && loudest(from(out, 4900)) == 0, "and fades out");
}

void changes() {
    verdot::FileSounds sounds(kRate);
    std::string problem;
    const int number = sounds.play(wav(std::vector<std::int32_t>(10000, 8000)), {}, problem);
    heard(sounds, 100);
    sounds.set_loudness(number, {0.0F, 1.0F});
    const auto out = heard(sounds, 1000);
    check(out[2] > 7900 && left(out, 900) == 0 && near(right(out, 900), 8000), "loudness changes without a jump");
    sounds.stop(number);
    check(!sounds.is_heard(number) && loudest(heard(sounds, 100)) == 0, "a sound is stopped");
    for (int i = 0; i < verdot::kMostSoundsAtOnce; i++) {
        sounds.play(wav({1, 2, 3}), {}, problem);
    }
    check(sounds.play(wav({1, 2, 3}), {}, problem) == 0 && !problem.empty(), "too many at once");
    heard(sounds, 100);
    check(sounds.play(wav({1}), {}, problem) > 0, "and room again when they are over");
}

void places() {
    const auto hears = [](verdot::Place from, float heading) { return heard_from(from, {{10.0F, 0.0F, 5.0F}, heading}, 20.0F, 1.0F); };
    const verdot::Loudness ahead = hears({10.0F, 0.0F, 4.0F}, 0.0F), to_the_right = hears({14.0F, 0.0F, 5.0F}, 0.0F), turned = hears({14.0F, 0.0F, 5.0F}, -90.0F),
                           behind_the_left = hears({14.0F, 0.0F, 5.0F}, 180.0F), away = hears({40.0F, 0.0F, 5.0F}, 0.0F);
    check(ahead.left == 1.0F && ahead.right == 1.0F, "near and ahead, both ears hear all of it");
    check(to_the_right.right > 2.0F * to_the_right.left && to_the_right.right < 1.0F, "to the right, the right ear hears more");
    check(std::abs(turned.left - turned.right) < 0.001F, "turned to it, both the same");
    check(behind_the_left.left > 2.0F * behind_the_left.right, "turned about, it is to the left");
    check(away.left == 0.0F && away.right == 0.0F, "out of reach");
    verdot::FileSounds sounds(kRate);
    std::string problem;
    const int number = sounds.play(wav(std::vector<std::int32_t>(100, 8000)), {0.0F, 0.0F}, problem);
    sounds.set_loudness(number, {1.0F, 1.0F});
    check(near(left(heard(sounds, 10), 0), 8000, 10), "a sound's loudness before it is heard has no ramp");
}

void vorbis(const std::vector<std::byte> &file) {
    verdot::FileSounds sounds(kRate);
    std::string problem;
    const int number = sounds.play(file, {}, problem);
    auto out = heard(sounds, kRate);
    int crossings = 0;
    for (std::size_t i = 4802; i < 40000; i += 2) {
        crossings += (out[i] >= 0) != (out[i - 2] >= 0) ? 1 : 0;
    }
    check(number > 0 && loudest(out) > 3000 && near(crossings, 2 * 441 * 17600 / kRate, 3), "an .ogg has its pitch");
    check(loudest(from(out, 24100)) == 0, "and its length");
    sounds.play_music(file, 1.0F, 0.0F, problem);
    out = heard(sounds, 4UL * kRate);
    int quiet = 0; // the loop is 5000 frames of the file, 100 whole waves of the tone: there is no gap and no jump in it
    for (std::size_t at = 4000; at + 400 < out.size(); at += 400) {
        quiet += loudest(std::span(out).subspan(at, 400)) < 3000 ? 1 : 0;
    }
    check(quiet == 0, "LOOPSTART and LOOPLENGTH: it goes on with no gap");
}

// Files cut short, and with bytes changed: whatever they do, they are done with
void broken(const std::vector<std::byte> &ogg) {
    std::mt19937 random(4); // NOLINT(bugprone-random-generator-seed): the same each time
    std::string problem;
    for (const std::vector<std::byte> &whole : {ogg, wav(std::vector<std::int32_t>(500, 1000), {2, 22050, 16})}) {
        for (int turn = 0; turn < 400; turn++) {
            std::vector<std::byte> file = whole;
            if (turn % 2 == 0) {
                file.resize(random() % file.size());
            }
            for (unsigned change = random() % 6; change > 0 && !file.empty(); change--) {
                file[random() % (turn % 3 == 0 ? std::min<std::size_t>(file.size(), 300) : file.size())] = static_cast<std::byte>(random());
            }
            verdot::FileSounds sounds(kRate);
            const bool played = sounds.play(file, {}, problem) > 0;
            check(played == problem.empty(), "a file is played, or there is a problem");
            sounds.play_music(std::move(file), 1.0F, 0.0F, problem);
            heard(sounds, 3000);
        }
    }
    verdot::FileSounds sounds(kRate);
    check(sounds.play(wav({1, 2}, {3, kRate, 16}), {}, problem) == 0 && !problem.empty(), "three channels");
    check(sounds.play(wav({1, 2}, {1, kRate, 32, 3}), {}, problem) == 0 && !problem.empty(), "numbers with a point");
    check(sounds.play(wav({}), {}, problem) == 0 && !problem.empty(), "no samples");
    check(sounds.play(std::vector<std::byte>(100), {}, problem) == 0 && !problem.empty(), "neither");
}

} // namespace

int main(int argc, char **argv) {
    if (argc != 2) {
        std::printf("usage: file_sounds_test tone.ogg\n");
        return 2;
    }
    std::ifstream in(argv[1], std::ios::binary);
    const std::vector<char> letters((std::istreambuf_iterator<char>(in)), {});
    std::vector<std::byte> ogg(letters.size());
    std::memcpy(ogg.data(), letters.data(), letters.size());
    check(!ogg.empty(), "the test's .ogg is there");
    a_sound();
    shapes();
    another_rate();
    music();
    changes();
    places();
    vorbis(ogg);
    broken(ogg);
    std::printf("%s\n", failures == 0 ? "ok" : "failed");
    return failures == 0 ? 0 : 1;
}
