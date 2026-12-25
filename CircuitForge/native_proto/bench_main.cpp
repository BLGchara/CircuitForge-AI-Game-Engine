#include "beam_kernel.hpp"
#include <chrono>
#include <cstdio>

int main() {
    using namespace overload_native;
    const Rect2f field{26.0f, 66.0f, 1254.0f, 694.0f};
    const std::vector<Rect2f> obstacles{
        {340, 180, 396, 298}, {340, 440, 396, 558},
        {880, 180, 936, 298}, {880, 440, 936, 558},
    };
    std::vector<TargetCircle> targets;
    for (int i = 0; i < 8; ++i) {
        targets.push_back({{650.0f + (i % 4) * 110.0f, 200.0f + (i / 4) * 240.0f}, 100.0f, 576.0f});
    }

    // Simulate 120 frames x 330 beam segments (equivalent to extreme 24-branch seek+split stress)
    constexpr int FRAMES = 120;
    constexpr int SEGS_PER_FRAME = 330;
    volatile float sink = 0.0f;

    auto t0 = std::chrono::steady_clock::now();
    for (int f = 0; f < FRAMES; ++f) {
        for (int s = 0; s < SEGS_PER_FRAME; ++s) {
            const float ang = -0.35f + 0.70f * (static_cast<float>(s % 24) / 24.0f);
            const Vec2 dir{std::cos(ang), std::sin(ang)};
            const auto r = trace_segment({160.0f + (s % 15) * 22.0f, 360.0f}, dir, 22.0f, field, obstacles, targets, 0ULL);
            sink += r.moved;
        }
    }
    auto t1 = std::chrono::steady_clock::now();
    const double total_ms = std::chrono::duration<double, std::milli>(t1 - t0).count();
    std::printf("C++20 Beam Kernel: %d frames x %d segs = %.3f ms total (avg %.4f ms/frame) [sink=%.1f]\n",
                FRAMES, SEGS_PER_FRAME, total_ms, total_ms / FRAMES, static_cast<double>(sink));
    return 0;
}
