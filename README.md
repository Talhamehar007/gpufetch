<p align="center"><img width=50% src="./pictures/gpufetch.png"></p>

<h4 align="center">Simple yet fancy GPU architecture fetching tool — macOS (Apple Silicon) + Linux Fork</h4>

<p align="center">
  <strong>Fork of <a href="https://github.com/Dr-Noob/gpufetch">Dr-Noob/gpufetch</a></strong> adding a native <strong>macOS Apple Silicon Metal + IOKit</strong> backend (M1 / M2 / M3 / M4 / M5), prebuilt macOS arm64 release binaries, and macOS build/CLI fixes.
</p>

<div align="center">
  <img height="22px" src="https://img.shields.io/github/v/tag/Talhamehar007/gpufetch?label=gpufetch&style=flat-square">
  <a href="https://github.com/Talhamehar007/gpufetch/releases">
    <img height="22px" src="https://img.shields.io/github/v/release/Talhamehar007/gpufetch?label=release&style=flat-square&color=38bdf8">
  </a>
  <a href="https://github.com/Talhamehar007/gpufetch/blob/master/LICENSE">
    <img height="22px" src="https://img.shields.io/github/license/Talhamehar007/gpufetch?color=orange&style=flat-square">
  </a>
</div>

<p align="center"> </p>

<p align="center">
gpufetch is a command-line tool written in C++ / Objective-C++ that displays GPU architecture information in a clean and beautiful way.
</p>

<p align="center">
<img width=80% src="./pictures/examples.gif">
</p>

### What This Fork Adds & Fixes (`v0.31`)
- **Native macOS Apple Silicon Backend (`src/metal/`):** Uses Apple **Metal** (`MTLCopyAllDevices`, Metal GPU family, ray tracing, threadgroup memory, max working set) and **IOKit** (`AGXAccelerator` `gpu-core-count` & `IOClass`, `pmgr` `voltage-states9` real hardware max GPU clock, `hw.memsize` unified memory) — zero external dependencies or `sudo` needed.
- **M1 / M2 / M3 / M4 / M5 Coverage:** Reports GPU cores, Execution Units (`16/core`), FP32 ALUs (`128/core`), LPDDR4X/5/5X unified memory + bus width, Peak FP32 & FP16 TFLOP/s, Dynamic Caching, Hardware RT, and Mesh Shading, plus an Apple ASCII logo and `--color apple` preset.
- **macOS Build System (`CMakeLists.txt` & `build.sh`):** Adds `ENABLE_METAL_BACKEND` (`OBJCXX`, Metal/Foundation/IOKit frameworks, skips Linux `pciutils`), fixes Bash 3.2 compatibility (`${BUILD_TYPE^}`), and adds `Darwin` `make -j$(sysctl -n hw.ncpu)`.
- **Upstream Fixes:** Fixes `--list-gpus` exit status (exits `0` on success instead of `1`), fixes `#ifdef BACKEND_AMD` → `#ifdef BACKEND_HSA` in `print_gpus_list()`, widens bus-width buffer for `1024 bit` GPUs, and replaces deprecated `sprintf` calls for a zero-warning AppleClang build.

```text
                      ..'             Name:        Apple M4
                  ,xNMM.              Processor:   AGXAcceleratorG16G
                .OMMMMo               uArch:       Apple G16
                lMM"                  Metal:       Apple 9 (Metal 3)
      .;loddo:.  .olloddol;.          Technology:  3nm
    cKMMMMMMMMMMNWMMMMMMMMMM0:        Max Freq.:   1578 MHz
  .KMMMMMMMMMMMMMMMMMMMMMMMWd.        Cores:       10
  XMMMMMMMMMMMMMMMMMMMMMMMX.          EUs:         160
 ;MMMMMMMMMMMMMMMMMMMMMMMM:           ALUs:        1280
 :MMMMMMMMMMMMMMMMMMMMMMMM:           Memory:      24 GiB LPDDR5X (Unified)
 .MMMMMMMMMMMMMMMMMMMMMMMMX.          Working Set: 17.8 GiB
  kMMMMMMMMMMMMMMMMMMMMMMMMWd.        Bus width:   128 bit
  'XMMMMMMMMMMMMMMMMMMMMMMMMMMk       TG Mem:      32 KB
   'XMMMMMMMMMMMMMMMMMMMMMMMMK.       Peak Perf.:  4.04 TFLOP/s
     kMMMMMMMMMMMMMMMMMMMMMMd         Peak (FP16): 8.08 TFLOP/s
      ;KMMMMMMMWXXWMMMMMMMk.          Features:    HW RT, Dynamic Caching, Mesh
        "cooc*"    "*coo'"
```

# Table of contents
<!-- UPDATE with: doctoc --notitle README.md -->
<!-- START doctoc generated TOC please keep comment here to allow auto update -->
<!-- DON'T EDIT THIS SECTION, INSTEAD RE-RUN doctoc TO UPDATE -->


- [Table of contents](#table-of-contents)
  - [1. Support](#1-support)
  - [2. Backends](#2-backends)
    - [2.1 CUDA backend is not enabled. Why?](#21-cuda-backend-is-not-enabled-why)
    - [2.2 The backend is enabled, but gpufetch is unable to detect my GPU](#22-the-backend-is-enabled-but-gpufetch-is-unable-to-detect-my-gpu)
  - [3. Installation (building from source)](#3-installation-building-from-source)
  - [4. Colors](#4-colors)
    - [4.1 Specifying a name](#41-specifying-a-name)
    - [4.2 Specifying the colors in RGB format](#42-specifying-the-colors-in-rgb-format)
  - [5. Bugs or improvements](#5-bugs-or-improvements)

<!-- END doctoc generated TOC please keep comment here to allow auto update -->

## 1. Support
gpufetch supports the following GPUs:

- **Apple Silicon** GPUs (M1 / M2 / M3 / M4 / M5 via native Metal + IOKit on **macOS**)
- **NVIDIA** GPUs (Compute Capability >= 2.0)
- **AMD** GPUs (Experimental) (RDNA 3.0, CDNA 3.0)
- **Intel** iGPUs (Generation >= Gen6)

Compilation is supported under **Linux** and **macOS** (Apple Silicon Metal backend).

## 2. Backends
gpufetch is made up of four backends:

- Metal backend (macOS / Apple Silicon)
- CUDA backend
- HSA backend
- Intel backend

Backends are enabled and disabled at **compile time**. When compiling gpufetch, check the CMake output to see which backends are enabled.

**gpufetch will only detect your GPU if the appropiate backend was enabled during compilation (e.g., will not detect your NVIDIA GPU if CUDA backend is disabled!)**

By default, CMake will try to enable all backends. However, backends can be manually disabled. See the `build.sh` script for instructions.

### 2.1 CUDA backend is not enabled. Why?
CUDA is mandatory to build gpufetch with CUDA backend enabled. However, when building gpufetch, cmake may be unable to find the CUDA installation. If CUDA is installed but CMake does not find it, you need to pass the CUDA path to cmake. You can do this easily by editing directly the `build.sh` script. For example:

```
cmake -DCMAKE_CUDA_COMPILER=/usr/local/cuda/bin/nvcc -DCMAKE_CUDA_COMPILER_TOOLKIT_ROOT=/usr/local/cuda/ ..
```

### 2.2 The backend is enabled, but gpufetch is unable to detect my GPU
First, make sure that your GPU is enabled. You can print enabled GPUs with `lspci`:

```
[drnoob@noob ~]$ lspci -nn | grep VGA
```

If there is a NVIDIA GPU or Intel iGPU in the system and the appropiate backend is enabled but gpufetch does not detect the GPU, please create a new issue with the provided error message (in the gpufetch output) on the [issues page](https://github.com/Dr-Noob/gpufetch/issues).

## 3. Installation

### macOS (Apple Silicon) — Prebuilt Binary
Download `gpufetch-v0.31-macos-arm64.tar.gz` from [GitHub Releases](https://github.com/Talhamehar007/gpufetch/releases/latest):

```bash
tar -xzf gpufetch-v0.31-macos-arm64.tar.gz
install -m 0755 gpufetch ~/.local/bin/gpufetch
gpufetch
```

### Building from Source
You will need (mandatory):

- C++ compiler (`clang++` via Xcode Command Line Tools on macOS, or `g++` on Linux)
- `zlib`
- `cmake`
- `make`

and optionally (Linux):

- CUDA (needed for CUDA backend)
- pciutils (a local copy will be downloaded if pciutils is not installed)

```bash
git clone https://github.com/Talhamehar007/gpufetch.git
cd gpufetch

# macOS (Apple Silicon)
./build.sh metal
install -m 0755 build/gpufetch ~/.local/bin/gpufetch
gpufetch

# Linux (pick one or more: cuda, hsa, intel)
./build.sh cuda
./gpufetch
```

## 4. Colors
By default, `gpufetch` will print the GPU logo with the system color scheme. However, you can set a custom color scheme in two different ways:

### 4.1 Specifying a name

 By specifying a name, gpufetch will use the specific colors of each manufacture. Valid values are:

- apple
- intel
- amd
- nvidia

```
./gpufetch --color intel (default color for Intel)
```

### 4.2 Specifying the colors in RGB format

5 colors must be given in RGB with the format: ``[R,G,B:R,G,B:R,G,B:R,G,B:R,G,B]``. These colors correspond to the GPU logo color (first 3 colors) and for the text colors (following 2).

```
./gpufetch --color 239,90,45:210,200,200:0,0,0:100,200,45:0,200,200
```

## 5. Bugs or improvements
See [gpufetch contributing guidelines](https://github.com/Dr-Noob/gpufetch/blob/master/CONTRIBUTING.md)
