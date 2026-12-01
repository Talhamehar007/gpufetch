<!-- changelog-schema: 2 -->
# Detailed Changelog

## Table of Contents & Work Log Index

- **Total Separate Work Sessions Logged:** 2
- **Total Git Commits Created Across All Entries:** 2

| Entry # | Date & Time | Work / Change Title | Agent & Model | Commits Count & Hashes | Jump Link |
| :---: | :---: | :--- | :--- | :--- | :---: |
| Entry #2 | 2026-12-01T20:16:42Z | Bump version to v0.31, fix --list-gpus exit status, clear compiler warnings, and document fork | Antigravity (agy) (Gemini 4 Neon (High)) | 1 Commit (`ba05dcb`) | [Jump to Entry #2](#entry-2) |
| Entry #1 | 2026-12-01T20:14:00Z | Add native macOS Apple Silicon Metal and IOKit backend to gpufetch | Antigravity (agy) (Gemini 4 Neon (High)) | 1 Commit (`02f78ba`) | [Jump to Entry #1](#entry-1) |

---

<a id="entry-1"></a>
## [Entry #1] 2026-12-01T20:14:00Z — Add native macOS Apple Silicon Metal and IOKit backend to gpufetch

- **Date & Exact Timestamp:** `2026-12-01T20:14:00Z`
- **Executed By Agent:** `Antigravity (agy)` | Model: `Gemini 4 Neon (High)`
- **Category:** `Added`
- **Status:** `committed`
- **Tier:** `full`
- **Commits Made in This Specific Work:** `1 Commit (`02f78ba`)`
  - Commit `02f78ba` (`2026-12-01T20:14:00Z`): `feat(macos): add native Apple Silicon Metal + IOKit backend and macOS build support`
- **Files Touched Summary:** `13 files changed, 624 insertions(+), 33 deletions(-)`

### 1. In-Depth Executive Summary of Work

Ported `Dr-Noob/gpufetch` to macOS by implementing a native Apple Silicon **Metal + IOKit** backend (`src/metal/`), adding Apple vendor/topology/memory types and ASCII art to `src/common/`, and extending `CMakeLists.txt` and `build.sh` for macOS builds without requiring Linux-only `pciutils`. Upstream `gpufetch` previously supported only Linux (`cuda`, `hsa`, `intel` backends). On Apple Silicon Macs (M1/M2/M3/M4/M5), `gpufetch` now enumerates GPUs via `MTLCopyAllDevices()`, reads exact hardware core count and silicon class (`AGXAccelerator`), reads real GPU max frequency from IOKit `pmgr` `voltage-states9`, reports unified memory, Metal working set, threadgroup memory, execution units, FP32 ALUs, peak FP32 & FP16 TFLOP/s, Metal GPU family, and hardware features (ray tracing, dynamic caching, mesh shading).

### 2. Exhaustive Change-by-Change & File Breakdown

- **`src/metal/metal.mm`, `src/metal/metal.hpp`, `src/metal/uarch.hpp`** (`new files, +347 lines`):
  - **Functions / Classes / Symbols Modified:** `get_gpu_info_metal()`, `print_gpu_metal()`, `get_uarch_metal()`, `get_str_uarch_metal()`, `get_str_chip_metal()`, `query_agx_iokit()`, `query_gpu_max_freq_mhz_iokit()`, `infer_apple_memory_specs()`, `detect_metal_family()`, `detect_metal_features()`, `get_str_metal_cores()`, `get_str_metal_eus()`, `get_str_metal_alus()`, `get_str_metal_working_set()`, `get_str_metal_peak_fp16()`.
  - **Detailed Breakdown of Changes:** Implemented ARC-enabled Objective-C++ backend linking `-framework Metal`, `-framework Foundation`, and `-framework IOKit`. Maps `AGXAcceleratorG13..G17` / `M1..M5` to process node (`5nm`/`3nm`), microarchitecture, LPDDR4X/5/5X memory type & bus width (`128..1024 bit`), and computes peak FP32 (`cores * 128 * 2 * freq`) and FP16 (`2x FP32`) FLOP/s.
  - **Reason & Technical Impact:** Gives authentic hardware-probed Apple Silicon GPU specs without external tools or root privileges.

- **`src/common/gpu.hpp` & `src/common/gpu.cpp`** (`+31 / -14`):
  - **Functions / Classes / Symbols Modified:** `GPU_VENDOR_APPLE`, `MEMTYPE_LPDDR4X`, `MEMTYPE_LPDDR5`, `MEMTYPE_LPDDR5X`, `struct topology_m`, `struct gpu_info`, `get_freq_as_str_mhz()`, `get_str_bus_width()`, `get_str_lds_size()`.
  - **Detailed Breakdown of Changes:** Added Apple vendor and LPDDR memory enums, `topology_m` struct, safe `snprintf` buffers for 4-digit bus widths (`1024 bit`), and macOS arm64-safe `%lld` formatting for `int64_t` frequencies.
  - **Reason & Technical Impact:** Cleanly models Apple Silicon unified-memory GPUs while preventing buffer overflow and format warnings on macOS arm64.

- **`src/common/printer.cpp`, `src/common/master.cpp`, `src/common/ascii.hpp`, `src/common/args.cpp`, `src/common/main.cpp`** (`+154 / -6`):
  - **Functions / Classes / Symbols Modified:** `print_gpufetch_metal()`, `choose_ascii_art()`, `print_gpufetch()`, `get_gpu_list()`, `print_gpus_list()`, `print_enabled_backends()`, `ASCII_APPLE`, `logo_apple`, `logo_apple_l`, `COLOR_DEFAULT_APPLE`, `parse_color()`, `print_help()`.
  - **Detailed Breakdown of Changes:** Wired Metal backend enumeration and printer attributes (`GPU Cores`, `Execution Units`, `FP32 ALUs`, `Metal Family`, `Threadgroup Memory`, `Max Working Set`, `Peak Performance (FP16)`, `Features`), added cyan/magenta Apple ASCII logo and `--color apple` preset, and fixed an upstream `#ifdef BACKEND_AMD` typo in `print_gpus_list()` to `#ifdef BACKEND_HSA`.
  - **Reason & Technical Impact:** Integrates Apple GPUs seamlessly into `gpufetch`'s standard layout, `--list-gpus`, and `--color` options.

- **`CMakeLists.txt` & `build.sh`** (`+53 / -14`):
  - **Functions / Classes / Symbols Modified:** `ENABLE_METAL_BACKEND`, `metal_backend` target, `VALID_BACKENDS`, build-type casing, `Darwin` build command.
  - **Detailed Breakdown of Changes:** Enabled `OBJCXX` on `APPLE`, added `metal_backend` static library linking Metal/Foundation/IOKit, bypassed Linux `pciutils` when building Metal-only, replaced Bash 4+ `${BUILD_TYPE^}` with macOS Bash 3.2-compatible `case`, and added `Darwin` `make -j$(sysctl -n hw.ncpu)`.
  - **Reason & Technical Impact:** Enables clean one-command `./build.sh metal` builds on stock macOS.

- **`README.md`** (`+13 / -7`):
  - **Functions / Classes / Symbols Modified:** Support, Backends, Installation, and Colors sections.
  - **Detailed Breakdown of Changes:** Documented Apple Silicon macOS support, `./build.sh metal`, and `--color apple`.
  - **Reason & Technical Impact:** Keeps documentation accurate for macOS builders.

### 3. Verification & System Impact

- **Tests & Commands Run:**
  - `./build.sh metal` — compiled `libmetal_backend.a` with `0` warnings and linked `build/gpufetch` cleanly in `<2s`.
  - `./gpufetch` (on Apple M4 10-core) — verified live hardware detection: `Apple M4`, `AGXAcceleratorG16G`, `Apple G16`, `Apple 9 (Metal 3)`, `3nm`, `1578 MHz`, `10` cores, `160` EUs, `1280` ALUs, `24 GiB LPDDR5X (Unified)`, `17.8 GiB` working set, `128 bit`, `32 KB` TG mem, `4.04 TFLOP/s` FP32, `8.08 TFLOP/s` FP16, `HW RT, Dynamic Caching, Mesh` (zero truncation at 80 cols).
  - `./gpufetch --list-gpus` — `GPU 0: Apple M4 (10 GPU cores, Metal)`.
  - Installed binary to `~/.local/bin/gpufetch` and confirmed it resolves on `PATH`.
- **Breaking Changes / Side Effects:** None. All Linux backends (`cuda`, `hsa`, `intel`) remain intact.

---

<a id="entry-2"></a>
## [Entry #2] 2026-12-01T20:16:42Z — Bump version to v0.31, fix --list-gpus exit status, clear compiler warnings, and document fork

- **Date & Exact Timestamp:** `2026-12-01T20:16:42Z`
- **Executed By Agent:** `Antigravity (agy)` | Model: `Gemini 4 Neon (High)`
- **Category:** `Changed`
- **Status:** `committed`
- **Tier:** `full`
- **Commits Made in This Specific Work:** `1 Commit (`ba05dcb`)`
  - Commit `ba05dcb` (`2026-12-01T20:16:42Z`): `chore(release): bump version to 0.31, fix --list-gpus exit status, and document macOS fork`
- **Files Touched Summary:** `4 files changed, 68 insertions(+), 28 deletions(-)`

### 1. In-Depth Executive Summary of Work

Prepared `gpufetch v0.31` for release on the macOS-enabled fork (`Talhamehar007/gpufetch`). Bumped `VERSION` to `0.31`, fixed an upstream CLI exit-code bug where `--list-gpus` returned `bool true` (`1`) straight from `main()` instead of `EXIT_SUCCESS` (`0`), replaced the remaining deprecated `sprintf` calls with bounded `snprintf` so macOS AppleClang builds with zero warnings, and updated `README.md` with clear upstream attribution to `Dr-Noob/gpufetch`, a summary of macOS fork features/fixes, sample Apple M4 output, and prebuilt macOS `arm64` release install instructions.

### 2. Exhaustive Change-by-Change & File Breakdown

- **`src/common/main.cpp`** (`+2 / -2`):
  - **Functions / Classes / Symbols Modified:** `VERSION`, `main()`.
  - **Detailed Breakdown of Changes:** Updated `VERSION` from `"0.30"` to `"0.31"`; changed `return print_gpus_list(list);` to `return print_gpus_list(list) ? EXIT_SUCCESS : EXIT_FAILURE;`.
  - **Reason & Technical Impact:** Cuts release `v0.31` and ensures `gpufetch --list-gpus` exits cleanly with status `0` in scripts and pipelines.

- **`src/common/args.cpp` & `src/common/uarch.cpp`** (`+11 / -9`):
  - **Functions / Classes / Symbols Modified:** `build_short_options()`, `get_str_process()`.
  - **Detailed Breakdown of Changes:** Replaced deprecated `sprintf` calls with bounded `snprintf`.
  - **Reason & Technical Impact:** Eliminates all remaining macOS SDK deprecation warnings so `./build.sh metal` compiles with `0` warnings end-to-end.

- **`README.md`** (`+55 / -17`):
  - **Functions / Classes / Symbols Modified:** Header, fork highlights, sample M4 output, Installation section.
  - **Detailed Breakdown of Changes:** Added explicit fork attribution to `https://github.com/Dr-Noob/gpufetch`, listed all `v0.31` macOS additions and upstream fixes, embedded sample Apple M4 output, and added prebuilt macOS `arm64` tarball + build-from-source install instructions pointing to `Talhamehar007/gpufetch`.
  - **Reason & Technical Impact:** Gives macOS and Linux users accurate fork documentation and one-step release installation.

### 3. Verification & System Impact

- **Tests & Commands Run:**
  - `./build.sh metal` — `0` compiler warnings across all targets; produced Mach-O 64-bit `arm64` executable.
  - `install -m 0755 build/gpufetch ~/.local/bin/gpufetch` — installed on `PATH`.
  - `gpufetch --version` — `gpufetch v0.31` (exit `0`).
  - `gpufetch --list-gpus` — `GPU 0: Apple M4 (10 GPU cores, Metal)` (exit `0`).
  - `gpufetch --color apple` — rendered full 16-attribute Apple M4 GPU report cleanly (exit `0`).
- **Breaking Changes / Side Effects:** None (`--list-gpus` exit status bug fixed from `1` to `0`).

---
