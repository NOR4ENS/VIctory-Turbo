# GTA VI — VIctory-NVIDIA-AMD Portable (AMD Radeon + 16/32 GB RAM)

A portable build based on `VIctory-NVIDIA` (`foxhound`), adapted for **AMD Radeon (RDNA 3 / RDNA 4)** GPUs and PCs with **16–32 GB RAM** without degrading graphics quality.

> The archive contains **no** game files (`*.rpf`, `game_scarlett_master.exe`) — you must use your own dump.

---

## Key Changes & Fixes

- **AMD FidelityFX PC Upscaler** (`amd_fidelityfx_upscaler_dx12.dll`, FSR 4.1.2 ML on RDNA 4 / FSR 3.1) instead of the heavy console upscaler.
- **Async HUDLess AMD FSR 3 Frame Gen 2x** (`amd_fidelityfx_framegeneration_dx12.dll`) — initializes on a separate thread (eliminating the 16-second startup freeze) without blurring the HUD.
- **5-Site GPU Watchdog Patch (30s -> 180s)** — eliminates crashes immediately after the loading screen (`+0x23cf683` / `5/5 sites patched`) and disables the slow per-resource residency wait for non-texture buffers (`VICTORY_WAIT_RESIDENT=textures`).
- **16 GB RAM Anti-Freeze (ReBAR + Texture Streaming)** — auto-allocates `VICTORY_WINDOWS_BAR_MB` (with >= 14 GB VRAM and ReBAR/SAM enabled, offloads up to 3 GB of buffers from `SHARED` RAM into free VRAM) and increases the texture queue budget (`TEXSPK_PASS_MS=24`, `CATCHUP=1`, `STAGE_MS=32`).
- **Portable Shader Warmup (`Warm-VIctory-AMD.cmd`)** — two-step pipeline warmup packed into `host-pipelines.bin` (`warm --library`); can be interrupted with `Ctrl+C` and resumed from where it left off.

---

## System Requirements

- **OS:** Windows 10 22H2 / Windows 11 x64
- **CPU:** AVX2 (6+ cores recommended)
- **GPU:** DirectX 12 SM 6.6 + Mesh Shaders (AMD RX 6000 / 7000 / 9000; `D3D12Core.dll` 1.620 is already included in `D3D12/`)
- **RAM:** 16 GB minimum (on 16 GB systems, a **32–40 GB pagefile on an SSD** is mandatory)
- **BIOS:** Enable **Resizable BAR / AMD Smart Access Memory (SAM)**

---

## Quick Start

1. Extract the archive to a folder on an SSD with **no non-ASCII/Cyrillic characters** in the path (e.g., `D:\VIctory-AMD`).
2. Run **`Play-VIctory-AMD.cmd`** (or drag and drop your `game_scarlett_master.exe` directly onto this `.cmd` file).
3. If the game path is not detected automatically, paste it into the console window and press `Enter` — it will be saved to `game-path.txt`.

### Included Batch Files
| File | Purpose |
|---|---|
| `Play-VIctory-AMD.cmd` | **Main:** Series S 1080p, PC FSR Quality + Async FSR 3 FG 2x |
| `Play-VIctory-AMD-NoFG.cmd` | Native rendering **without Frame Gen** (lowest input lag, lower VRAM usage for 8 GB cards) |
| `Play-VIctory-AMD-SeriesX-1440p.cmd` | Series X 1440p + FG (**32+ GB RAM** and **16+ GB VRAM** recommended) |
| `Warm-VIctory-AMD.cmd` | Full pipeline warmup (`/fast` — first 3,000, `/used` — used only) |

---

## Hotkeys & Controls

- `F1` — built-in VIctory settings menu
- `F2` or `~` — capture mouse for camera (`Esc` releases the cursor)
- `F3` — live HUD (FPS, CPU/GPU, RAM, VRAM, queues)
- `F11` / `Alt+Enter` — borderless window / fullscreen
- **Keyboard Gamepad (`VICTORY_ONE_PAD=1`):** `Enter` = A, `Backspace` = B, `WASD` = move, `IJKL` = camera, `Z/C` = LT/RT, `Arrow keys` = D-Pad.

---

## FAQ

- **Why is AMD limited to 2x Frame Gen?**  
  The official `amd_fidelityfx_framegeneration_dx12.dll` (FSR 3 FG) only supports 2x mode (1 generated frame per 1 real frame). The 3x/4x/6x options in the F1 menu only work with DLSS 4 MFG on NVIDIA RTX 50 series GPUs.
- **Heavy stuttering and missing textures during the first few minutes in the city**  
  Run `Warm-VIctory-AMD.cmd` at least with the `/fast` flag (`Warm-VIctory-AMD.cmd /fast`) to pre-compile the main pipelines and build `host-pipelines.bin`, and verify that ReBAR / Above 4G Decoding is enabled in BIOS.
- **Where are logs and saves stored?**  
  Log: `logs\latest.log`. Saves and cache: `data\7952987A\storage` and `cache\`.

License: GPL-3.0-or-later ([LICENSE](LICENSE)).