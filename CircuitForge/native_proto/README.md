# Native C++20 Beam Kernel Prototype（GDExtension 热路径原型）

本目录提供与 `chara/scripts/beam.gd` 算法严格对齐的 **C++20 零分配光学求交核心**，用于向引擎团队展示将 GDScript 极限热路径下沉到 Godot 4 GDExtension（C++）的工程路径：

- `beam_kernel.hpp`：无分支 Slab 射线-矩形求交 + 紧致 AABB 预剔除 + 64-bit `seen_mask` 位图穿透判定（单段 0 次堆分配）。
- `bench_main.cpp`：与 `CircuitForge/bench_runner.gd` 等量（`120 帧 × 330 段`）的独立压测入口。

## 编译与运行示例（安装 MSVC / MinGW-w64 / Clang 后执行）

```powershell
# MinGW g++
g++ -O3 -std=c++20 bench_main.cpp -o bench_beam.exe
.\bench_beam.exe

# MSVC (Developer PowerShell)
cl /O2 /std:c++20 bench_main.cpp /Fe:bench_beam.exe
.\bench_beam.exe
```
