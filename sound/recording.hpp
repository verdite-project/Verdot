// A sound file as frames of floats, decoded a little at a time
#pragma once

#include <array>
#include <cstddef>
#include <cstdint>
#include <memory>
#include <span>
#include <string>
#include <vector>

namespace verdot {

using Frame = std::array<float, 2>; // left, right; a file of one channel has both the same

class Recording {
public:
    // .ogg or .wav, by what the file starts with; nothing with the problem
    static std::unique_ptr<Recording> open(std::vector<std::byte> file, std::string &problem);

    virtual ~Recording() = default;
    Recording(const Recording &) = delete;
    Recording &operator=(const Recording &) = delete;

    virtual int rate_hz() const = 0;
    virtual std::int64_t frame_count() const = 0; // at least 1
    // How many it had, up to all of `frames`; 0 at the end, or where the file is broken
    virtual std::size_t read(std::span<Frame> frames) = 0;
    virtual bool go_to(std::int64_t frame) = 0;

    std::int64_t loop_start() const { return loop_start_; }
    std::int64_t loop_end() const { return loop_end_; }

protected:
    Recording() = default;
    void set_loop(std::int64_t start, std::int64_t end);

private:
    std::int64_t loop_start_ = 0, loop_end_ = 0;
};

} // namespace verdot
