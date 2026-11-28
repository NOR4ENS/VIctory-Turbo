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
- **Persistent Configuration** — Settings saved to `victory-config.json` survive restarts; F1 menu changes persist via the in-game overlay (F4 to save).
- **GPU Load Presets** — Three modes: `balanced` (default, hardware-aware), `performance` (aggressive for high-end), `low-gpu` (reduced VRAM, no frame gen, minimal workers).
- **Unified Installer** — `Install-VIctory-AMD.cmd` creates directories, shortcuts, registers uninstaller, and optionally runs warmup.
- **Headless Warmup** — `warm.ps1 -Headless` records pipelines without opening a visible game window.

---

## System Requirements

- **OS:** Windows 10 22H2 / Windows 11 x64
- **CPU:** AVX2 (6+ cores recommended)
- **GPU:** DirectX 12 SM 6.6 + Mesh Shaders (AMD RX 6000 / 7000 / 9000; `D3D12Core.dll` 1.620 is already included in `D3D12/`)
- **RAM:** 16 GB minimum (on 16 GB systems, a **32–40 GB pagefile on an SSD** is mandatory)
- **BIOS:** Enable **Resizable BAR / AMD Smart Access Memory (SAM)**

---

## Quick Start

### Option 1: One-Command Install (Recommended)

```cmd
Install-VIctory-AMD.cmd /desktop /startmenu /autowarm
```

This will:
- Create all required directories (`cache`, `data`, `logs`, `tmp`, `pipelines`)
- Copy `victory-config.json.example` to `victory-config.json`
- Create Desktop and Start Menu shortcuts for Play, Warmup, and Settings
- Register an uninstaller in Windows Programs & Features
- Run headless shader warmup automatically
- Set GPU mode to `balanced` (hardware-aware defaults)

### Option 2: Manual Setup

1. Extract the archive to a folder on an SSD with **no non-ASCII/Cyrillic characters** in the path (e.g., `D:\VIctory-AMD`).
2. Run **`Play-VIctory-AMD.cmd`** (or drag and drop your `game_scarlett_master.exe` directly onto this `.cmd` file).
3. If the game path is not detected automatically, paste it into the console window and press `Enter` — it will be saved to `game-path.txt`.
4. Run **`Warm-VIctory-AMD.cmd`** (or `Warm-VIctory-AMD.cmd /fast` for a quick warmup) to compile shader pipelines.
5. Press `F1` in-game to open settings, adjust as needed, press `F4` to save to `victory-config.json`.

### Included Batch Files

| File | Purpose |
|---|---|
| `Play-VIctory-AMD.cmd` | **Main:** Series S 1080p, PC FSR Quality + Async FSR 3 FG 2x |
| `Play-VIctory-AMD-NoFG.cmd` | Native rendering **without Frame Gen** (lowest input lag, lower VRAM usage for 8 GB cards) |
| `Play-VIctory-AMD-SeriesX-1440p.cmd` | Series X 1440p + FG (**32+ GB RAM** and **16+ GB VRAM** recommended) |
| `Warm-VIctory-AMD.cmd` | Full pipeline warmup (`/fast` — first 3,000, `/used` — used only) |
| `Install-VIctory-AMD.cmd` | **Unified installer** — directories, shortcuts, config, optional auto-warmup |

### Installer Options

```cmd
Install-VIctory-AMD.cmd [options]

Options:
  /desktop        Create Desktop shortcuts (Play, Warmup, Settings)
  /startmenu      Create Start Menu shortcuts
  /autowarm       Run headless shader warmup after install
  /noffx          Skip FidelityFX DLL check
  /force          Overwrite existing victory-config.json
  /uninstall      Run uninstaller
  /check          Only verify dependencies, don't install
  /lowgpu         Set default GPU mode to low-gpu
  /performance    Set default GPU mode to performance
  /balanced       Set default GPU mode to balanced (default)
  /game:"PATH"    Pre-configure game executable path
```

---

## Hotkeys & Controls

- `F1` — built-in VIctory settings menu
- `F2` or `~` — capture mouse for camera (`Esc` releases the cursor)
- `F3` — live HUD (FPS, CPU/GPU, RAM, VRAM, queues)
- `F4` — **Save current F1 menu settings to `victory-config.json`**
- `F11` / `Alt+Enter` — borderless window / fullscreen
- **Keyboard Gamepad (`VICTORY_ONE_PAD=1`):** `Enter` = A, `Backspace` = B, `WASD` = move, `IJKL` = camera, `Z/C` = LT/RT, `Arrow keys` = D-Pad.

---

## Configuration System

### Priority Order (highest wins)

1. **Command-line arguments** (e.g., `-GpuMode low-gpu`)
2. **Environment variables** (`VICTORY_*`)
3. **`victory-config.json`** (user-editable, persisted)
4. **Hardware-aware defaults** (auto-detected VRAM, RAM, CPU cores, storage type)

### GPU Modes (`-GpuMode`)

| Mode | Texture Room | Workers | Frame Gen | Best For |
|---|---|---|---|---|
| `low-gpu` | 65% (capped) | 2 | Disabled | 8 GB VRAM, laptops, low power |
| `balanced` | Hardware-aware (70-80%) | 3-6 | Enabled | Most systems (default) |
| `performance` | +5% vs balanced | +1 vs balanced | Enabled | 14+ GB VRAM, 32+ GB RAM, high-end |

### victory-config.json

All tunable parameters are in `victory-config.json` (copied from `victory-config.json.example` on first run). Key sections:

```json
{
  "gpuMode": "balanced",
  "textureRoomPercent": 75,
  "pipelineWorkers": 3,
  "thinThreads": 3,
  "joinParts": 6,
  "dstorageWorkers": 4,
  "frameGen": true,
  "upscaleMode": "quality",
  "console": "series-s",
  "native1440p": false,
  "allowTearing": true,
  "vsync": false,
  "borderless": true,
  "residency": true,
  "allocatorTrim": true,
  "windowsBarMb": 0,
  "windowsBarMbAuto": true
}
```

**Editing:** Double-click **VIctory AMD Settings.lnk** (created by installer) or open `victory-config.json` in Notepad. Changes take effect on next launch.

**In-game F1 menu:** Changes made in the F1 overlay can be saved with `F4` — this writes to `victory-config.json` so they persist across sessions.

---

## Warmup System

### Two-Step Process

1. **Booking (Step 1):** Launches the game briefly to record which pipelines it uses (`known-pipelines.bin`). Takes ~5 minutes.
2. **Compilation (Step 2):** Compiles recorded pipelines into `host-pipelines.bin` at idle priority. Can be interrupted with `Ctrl+C` and resumed.

### Usage

```cmd
# Full warmup (recommended before first play)
Warm-VIctory-AMD.cmd

# Quick warmup (first 3000 pipelines only)
Warm-VIctory-AMD.cmd /fast

# Only used pipelines (after playing for a while)
Warm-VIctory-AMD.cmd /used

# Check if warmup is complete
Warm-VIctory-AMD.cmd /check
```

### Advanced (PowerShell Direct)

```powershell
# Headless booking (no game window) + compilation
.\scripts\warm.ps1 -Headless -SkipBook

# Skip booking if already have known-pipelines.bin
.\scripts\warm.ps1 -SkipBook

# Custom limits
.\scripts\warm.ps1 -Limit 5000 -Jobs 4

# Force re-booking
.\scripts\warm.ps1 -Book
```

**Headless mode (`-Headless`):** Runs the booking step without showing the game window — ideal for servers, CI, or background warmup. Uses a shorter timeout (3 min vs 5 min) since no manual interaction is needed.

---

## Hardware Detection & Auto-Tuning

The launcher automatically detects:

| Component | Detection Method | Used For |
|---|---|---|
| **VRAM** | Registry `HardwareInformation.qwMemorySize` | Texture room %, ReBAR budget, join parts |
| **System RAM** | `Win32_ComputerSystem` | Pagefile warnings, Series X profile eligibility |
| **CPU Cores** | `[Environment]::ProcessorCount` | Pipeline workers, thin threads |
| **Storage** | `Get-PhysicalDisk` MediaType | DStorage workers, I/O mode (HDD vs SSD) |

### VRAM Tiers

| VRAM | Texture Room | Join Parts | ReBAR Budget |
|---|---|---|---|
| < 8 GB | 65% | 4 | 0 MB |
| 8–10 GB | 70% | 5 | 0 MB |
| 10–14 GB | 75% | 6 | 1024 MB |
| 14+ GB | 80% | 8 | 3072 MB |

---

## Directory Structure (Portable)

```
VIctory-Turbo/
├── victory-nvidia-amd.exe      # Main launcher binary
├── victory-config.json         # Your settings (created by installer)
├── victory-config.json.example # Template with all options
├── game-path.txt               # Saved game executable path
├── ffx/                        # FidelityFX DLLs (FSR, FG)
├── D3D12/                      # D3D12Core.dll for Mesh Shaders
├── scripts/
│   ├── play.ps1                # Main launcher script
│   ├── warm.ps1                # Warmup script
│   ├── config.psm1             # Shared config module
│   ├── Install-VIctory-AMD.ps1 # Unified installer
│   └── Uninstall-VIctory-AMD.ps1 # Auto-generated uninstaller
├── Play-VIctory-AMD.cmd        # Launcher wrapper (default)
├── Play-VIctory-AMD-NoFG.cmd   # No frame gen
├── Play-VIctory-AMD-SeriesX-1440p.cmd # Series X 1440p
├── Warm-VIctory-AMD.cmd        # Warmup wrapper
├── Install-VIctory-AMD.cmd     # Installer wrapper
├── cache/                      # Shader cache (auto-created)
├── data/                       # Game saves & data (auto-created)
├── logs/                       # latest.log (auto-created)
├── tmp/                        # Temp files (auto-created)
└── pipelines/
    ├── known-pipelines.bin     # Recorded pipeline list
    ├── warm-complete.txt       # Warmup completion marker
    └── host-pipelines.bin      # Compiled pipeline cache
```

All paths are relative — move the entire folder anywhere and it works.

---

## FAQ

- **Why is AMD limited to 2x Frame Gen?**  
  The official `amd_fidelityfx_framegeneration_dx12.dll` (FSR 3 FG) only supports 2x mode (1 generated frame per 1 real frame). The 3x/4x/6x options in the F1 menu only work with DLSS 4 MFG on NVIDIA RTX 50 series GPUs.

- **Heavy stuttering and missing textures during the first few minutes in the city**  
  Run `Warm-VIctory-AMD.cmd` at least with the `/fast` flag to pre-compile the main pipelines and build `host-pipelines.bin`, and verify that ReBAR / Above 4G Decoding is enabled in BIOS.

- **Where are logs and saves stored?**  
  Log: `logs\latest.log`. Saves and cache: `data\7952987A\storage` and `cache\`.

- **Settings don't save / reset after reload**  
  Ensure you press `F4` in the F1 menu to write changes to `victory-config.json`. The launcher loads this file on every start. If using the cmd wrappers, they pass `-ConfigPath victory-config.json` automatically.

- **GPU usage too high / VRAM OOM**  
  Use `-GpuMode low-gpu` (or set `"gpuMode": "low-gpu"` in config). This caps texture room at 65%, reduces workers to 2, disables frame gen, and forces performance upscale mode.

- **How do I uninstall?**  
  Run `scripts\Uninstall-VIctory-AMD.ps1` (or use Windows "Add or Remove Programs" if installed with admin rights). This removes generated directories, shortcuts, and config but preserves the source folder.

---

## License

GPL-3.0-or-later ([LICENSE](LICENSE)).