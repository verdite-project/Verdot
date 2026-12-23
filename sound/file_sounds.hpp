// Sounds and music from a mod's own files, mixed into what a game puts out. Both games' ports have this in common: they give
// it a file's bytes and, for every piece of sound they send to the device, the samples to add to.
//
// One thread at a time: a port whose sound is made on a thread of its own calls all of this under its sound lock.
#pragma once

#include <cstddef>
#include <cstdint>
#include <memory>
#include <span>
#include <string>
#include <vector>

namespace verdot {

inline constexpr std::size_t kMostSoundBytes = std::size_t{64} << 20; // of a file
inline constexpr int kMostSoundsAtOnce = 32;                          // and the music

// How loud each ear hears it: 1 is as the file has it
struct Loudness {
    float left = 1.0F;
    float right = 1.0F;
};

// A place in metres, y up
struct Place {
    float x = 0.0F, y = 0.0F, z = 0.0F;
};

// Who hears: at a place, looking along a heading in degrees, 0 to -Z and growing to the left, as Godot has them
struct Listener {
    Place at;
    float heading_degrees = 0.0F;
};

// How loud a sound at a place is to them: full near it, less and less further away, nothing from `reach_m` on
Loudness heard_from(Place from, const Listener &listener, float reach_m, float loudness);

class FileSounds {
public:
    explicit FileSounds(int rate_hz); // of the samples `mix` adds to
    ~FileSounds();
    FileSounds(const FileSounds &) = delete;
    FileSounds &operator=(const FileSounds &) = delete;

    // An .ogg (Vorbis) or .wav (PCM of 8, 16 or 24 bits), of one or two channels, from its start. The sound's number, or 0 with
    // the problem: what is wrong with the file, or that too many are heard.
    int play(std::vector<std::byte> file, Loudness loudness, std::string &problem);
    // The same over and over, in place of the music before, which it takes `fade_s` to follow. False with the problem: that goes on.
    // A file with the comments LOOPSTART (and LOOPLENGTH), in samples, goes back to there; else to its start.
    bool play_music(std::vector<std::byte> file, float loudness, float fade_s, std::string &problem);

    // Nothing when it is over
    void set_loudness(int sound, Loudness loudness);
    void stop(int sound);
    bool is_heard(int sound) const;

    void stop_music(float fade_s);
    bool is_music_heard() const; // not one that is fading out

    void stop_all();

    // Adds what is heard to `samples`, left and right in turn, and goes on by as much. The players' own volumes, 0 to 1.
    void mix(std::span<std::int16_t> samples, float sounds_volume, float music_volume);

private:
    struct Voice;
    struct Music;
    int rate_hz_;
    int last_number_ = 0;
    std::vector<Voice> sounds_;
    std::vector<Music> music_; // the last is the one heard; those before fade out
};

} // namespace verdot
