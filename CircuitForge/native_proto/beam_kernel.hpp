#pragma once
// Portable C++20 zero-allocation hot-path kernel prototype mirroring chara/scripts/beam.gd.
// Designed for drop-in Godot 4 GDExtension binding (godot-cpp) to accelerate multi-branch
// ray-obstacle / ray-target intersections and AABB pre-culling beyond GDScript speed.

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <limits>
#include <span>
#include <vector>

namespace overload_native {

struct Vec2 {
    float x = 0.0f;
    float y = 0.0f;
};

struct Rect2f {
    float x0 = 0.0f, y0 = 0.0f;
    float x1 = 0.0f, y1 = 0.0f;
};

struct TargetCircle {
    Vec2 pos;
    float hp = 0.0f;
    float radius_sq = 576.0f; // 24 px default
};

struct SegmentResult {
    float moved = 0.0f;
    int32_t hit_target = -1;
    int32_t wall_axis = -1; // -1 none, 0 X, 1 Y
    bool hit_wall = false;
};

// Branchless slab ray-AABB test with tight segment AABB pre-rejection (zero heap allocations).
inline bool ray_rect_slab(
    Vec2 p, Vec2 d, const Rect2f& r, float max_d, float& out_t, int32_t& out_axis
) noexcept {
    float tmin = 0.0f;
    float tmax = max_d;
    int32_t axis = -1;

    if (std::fabs(d.x) < 1e-5f) {
        if (p.x < r.x0 || p.x > r.x1) return false;
    } else {
        const float inv = 1.0f / d.x;
        float t1 = (r.x0 - p.x) * inv;
        float t2 = (r.x1 - p.x) * inv;
        if (t1 > t2) std::swap(t1, t2);
        if (t1 > tmin) { tmin = t1; axis = 0; }
        tmax = std::min(tmax, t2);
        if (tmin > tmax) return false;
    }

    if (std::fabs(d.y) < 1e-5f) {
        if (p.y < r.y0 || p.y > r.y1) return false;
    } else {
        const float inv = 1.0f / d.y;
        float t1 = (r.y0 - p.y) * inv;
        float t2 = (r.y1 - p.y) * inv;
        if (t1 > t2) std::swap(t1, t2);
        if (t1 > tmin) { tmin = t1; axis = 1; }
        tmax = std::min(tmax, t2);
        if (tmin > tmax) return false;
    }

    if (axis < 0 || tmin >= max_d) return false;
    out_t = tmin;
    out_axis = axis;
    return true;
}

// Single-step optical raycast against arena bounds, solid obstacles, and active targets.
inline SegmentResult trace_segment(
    Vec2 p,
    Vec2 dir,
    float max_dist,
    const Rect2f& field,
    std::span<const Rect2f> obstacles,
    std::span<const TargetCircle> targets,
    uint64_t seen_mask
) noexcept {
    SegmentResult res{};
    float end_at = max_dist;
    int32_t wall_axis = -1;

    if (std::fabs(dir.x) > 1e-5f) {
        const float edge = (dir.x > 0.0f) ? field.x1 : field.x0;
        const float dw = std::max(0.0f, (edge - p.x) / dir.x);
        if (dw < end_at) { end_at = dw; wall_axis = 0; }
    }
    if (std::fabs(dir.y) > 1e-5f) {
        const float edge = (dir.y > 0.0f) ? field.y1 : field.y0;
        const float dw = std::max(0.0f, (edge - p.y) / dir.y);
        if (dw < end_at) { end_at = dw; wall_axis = 1; }
    }

    const float ex = p.x + dir.x * end_at;
    const float ey = p.y + dir.y * end_at;
    const float minx = std::min(p.x, ex), maxx = std::max(p.x, ex);
    const float miny = std::min(p.y, ey), maxy = std::max(p.y, ey);

    for (const auto& ob : obstacles) {
        if (maxx < ob.x0 || minx > ob.x1 || maxy < ob.y0 || miny > ob.y1) continue;
        float t_hit = 0.0f;
        int32_t ax = -1;
        if (ray_rect_slab(p, dir, ob, end_at, t_hit, ax)) {
            end_at = t_hit;
            wall_axis = ax;
        }
    }

    int32_t best_target = -1;
    float best_at = end_at;
    for (size_t j = 0; j < targets.size(); ++j) {
        if (targets[j].hp <= 0.0f) continue;
        if (j < 64 && ((seen_mask >> j) & 1ULL)) continue;
        const float rx = targets[j].pos.x - p.x;
        const float ry = targets[j].pos.y - p.y;
        const float along = rx * dir.x + ry * dir.y;
        if (along < -24.0f || along > best_at + 24.0f) continue;
        const float disc = targets[j].radius_sq - (rx * rx + ry * ry) + along * along;
        if (disc < 0.0f) continue;
        const float sd = std::sqrt(disc);
        if (along + sd < 0.0f) continue;
        const float at = std::max(0.0f, along - sd);
        if (at <= best_at) {
            best_at = at;
            best_target = static_cast<int32_t>(j);
        }
    }

    if (best_target >= 0) {
        res.moved = best_at;
        res.hit_target = best_target;
        res.hit_wall = false;
        res.wall_axis = -1;
    } else {
        res.moved = end_at;
        res.hit_target = -1;
        res.hit_wall = (wall_axis >= 0);
        res.wall_axis = wall_axis;
    }
    return res;
}

} // namespace overload_native
