param(
    [ValidateSet('default', 'nofg', 'seriesx')]
    [string]$Mode = 'default',
    [string]$GameExe = ''
)

$ErrorActionPreference = 'Continue'
$Root = Split-Path -Parent $PSScriptRoot
$Runner = Join-Path $Root 'victory-nvidia-amd.exe'
$FfxDir = Join-Path $Root 'ffx'
$CacheDir = Join-Path $Root 'cache'
$DataDir = Join-Path $Root 'data'
$LogsDir = Join-Path $Root 'logs'
$TmpDir = Join-Path $Root 'tmp'
$GamePathFile = Join-Path $Root 'game-path.txt'

if (-not (Test-Path -LiteralPath $Runner)) {
    Write-Host "ERROR: victory-nvidia-amd.exe not found next to scripts: $Runner" -ForegroundColor Red
    exit 2
}

$null = New-Item -ItemType Directory -Force $CacheDir, $DataDir, $LogsDir, $TmpDir

$savedGameExeEnv = $env:VICTORY_GAME_EXE
Get-ChildItem Env:VICTORY_* -ErrorAction SilentlyContinue | ForEach-Object { Remove-Item "Env:$($_.Name)" -ErrorAction SilentlyContinue }

function Resolve-GameExe([string]$ExplicitArg, [string]$EnvArg) {
    $candidates = New-Object Collections.Generic.List[string]
    if ($ExplicitArg) { $candidates.Add($ExplicitArg.Trim().Trim('"')) }
    if ($EnvArg) { $candidates.Add($EnvArg.Trim().Trim('"')) }
    if (Test-Path -LiteralPath $GamePathFile) {
        $fromFile = Get-Content -LiteralPath $GamePathFile -ErrorAction SilentlyContinue |
            ForEach-Object { $_.Trim() } |
            Where-Object { $_ -and -not $_.StartsWith('#') } |
            Select-Object -First 1
        if ($fromFile) { $candidates.Add($fromFile.Trim('"')) }
    }
    $candidates.Add((Join-Path $Root 'game_scarlett_master.exe'))

    $drives = @('C:', 'D:', 'E:', 'F:', 'G:')
    $relDirs = @(
        'GTA6.Xbox.v1.0.2.1-CYBERLEEK',
        'GTA6',
        'Games\GTA6.Xbox.v1.0.2.1-CYBERLEEK',
        'Games\GTA6',
        'My Games\Series X\GTA6.Xbox.v1.0.2.1-CYBERLEEK',
        'My Games\Series X\GTA6'
    )
    foreach ($d in $drives) {
        if (-not (Test-Path -LiteralPath "$d\")) { continue }
        foreach ($rel in $relDirs) {
            $candidates.Add("$d\$rel\game_scarlett_master.exe")
        }
    }

    foreach ($c in $candidates) {
        if (-not $c) { continue }
        $p = if ((Test-Path -LiteralPath $c -PathType Container)) { Join-Path $c 'game_scarlett_master.exe' } else { $c }
        if (Test-Path -LiteralPath $p -PathType Leaf) {
            return (Resolve-Path -LiteralPath $p).Path
        }
    }

    Write-Host ''
    Write-Host 'game_scarlett_master.exe was not found automatically.' -ForegroundColor Yellow
    Write-Host 'Drag and drop game_scarlett_master.exe (or the game folder) into this window and press Enter:'
    $userInput = (Read-Host 'Path').Trim().Trim('"')
    if (-not $userInput) { return $null }
    $resolved = if (Test-Path -LiteralPath $userInput -PathType Container) {
        Join-Path $userInput 'game_scarlett_master.exe'
    } else {
        $userInput
    }
    if (Test-Path -LiteralPath $resolved -PathType Leaf) {
        $full = (Resolve-Path -LiteralPath $resolved).Path
        Set-Content -LiteralPath $GamePathFile $full -Encoding UTF8
        Write-Host "Saved game path to $GamePathFile" -ForegroundColor Green
        return $full
    }
    return $null
}

$foundExe = Resolve-GameExe $GameExe $savedGameExeEnv
if (-not $foundExe) {
    Write-Host 'ERROR: Valid game_scarlett_master.exe path is required to launch.' -ForegroundColor Red
    exit 1
}

# Hardware detection for clean portable tuning
$ramGb = 16.0
try {
    $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    if ($cs -and $cs.TotalPhysicalMemory) {
        $ramGb = [Math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    }
} catch {}

$gpuName = 'AMD GPU'
$vramMb = 8192
try {
    $present = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
    $presentNames = @($present | ForEach-Object { $_.Name })
    $regClass = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    $best = Get-ChildItem $regClass -ErrorAction SilentlyContinue |
        Where-Object { $_.PSChildName -match '^\d{4}$' } |
        ForEach-Object {
            $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
            if (-not $p -or -not $p.DriverDesc) { return }
            $raw = $p.'HardwareInformation.qwMemorySize'
            if ($raw -is [byte[]] -and $raw.Length -ge 8) { $raw = [BitConverter]::ToInt64($raw, 0) }
            $mb = if ($raw) { [int64]([int64]$raw / 1MB) } else { 0 }
            [pscustomobject]@{ Name = "$($p.DriverDesc)"; MB = $mb }
        } |
        Where-Object { $_.MB -gt 0 -and ($presentNames.Count -eq 0 -or $presentNames -contains $_.Name) } |
        Sort-Object MB -Descending |
        Select-Object -First 1
    if ($best) {
        $gpuName = $best.Name
        $vramMb = [int]$best.MB
    } elseif ($present.Count -gt 0) {
        $gpuName = $present[0].Name
    }
} catch {}

$cores = [Math]::Max(4, [Environment]::ProcessorCount)
$workers = [Math]::Max(2, [Math]::Min(6, [int][Math]::Floor($cores / 2)))

$driveLetter = $foundExe.Substring(0, 1).ToUpperInvariant()
$isHdd = $false
try {
    $part = Get-Partition -DriveLetter $driveLetter -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($part) {
        $disk = Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DeviceId -eq "$($part.DiskNumber)" } | Select-Object -First 1
        if ($disk -and $disk.MediaType -eq 'HDD') { $isHdd = $true }
    }
} catch {}

$windowsBarMb = if ($vramMb -ge 14000) { 3072 } elseif ($vramMb -ge 9500) { 1024 } else { 0 }

$console = if ($Mode -eq 'seriesx') { 'series-x' } else { 'series-s' }
$useFg = ($Mode -ne 'nofg')
if ($Mode -eq 'seriesx' -and $ramGb -le 20.0) {
    Write-Host "WARNING: Host RAM is $ramGb GB. Series X 1440p profile needs heavy pagefile and may stutter vs Series S." -ForegroundColor Yellow
}

# Portable paths (zero hardcoded system paths)
$env:VICTORY_GAME_DIR = Split-Path -Parent $foundExe
$env:VICTORY_CACHE_DIR = $CacheDir
$env:VICTORY_DATA_DIR = $DataDir
$env:VICTORY_FIDELITYFX_DIR = $FfxDir
$env:TEMP = $TmpDir
$env:TMP = $TmpDir

if ($isHdd) {
    $env:VICTORY_DSTORAGE_IO = 'one'
    $env:VICTORY_DSTORAGE_WORKERS = '4'
    $storageLabel = "HDD ($($driveLetter):)"
} else {
    $env:VICTORY_DSTORAGE_IO = 'overlapped'
    $env:VICTORY_DSTORAGE_WORKERS = '6'
    $storageLabel = "SSD ($($driveLetter):)"
}
$env:VICTORY_DSTORAGE_STAGING_MB = '64'

$env:VICTORY_LOG = 'warn,victory_gpu::host=info,victory_gpu::streamline=info'
$env:VICTORY_TIMER_LOG = '1'

# AMD Upscaler + Optional Async HUDLess FSR 3 Frame Gen 2x
$env:VICTORY_MENU_CONSOLE = $console
$env:VICTORY_FSR_UPSCALE = '1'
$env:VICTORY_FSR_FRAMEGEN = if ($useFg) { '1' } else { '0' }
$env:VICTORY_FRAMEGEN_HUDLESS = '1'
if ($Mode -eq 'seriesx') {
    $env:VICTORY_NATIVE_1440P = '1'
    $env:VICTORY_DLSS_MODE = 'performance'
} else {
    $env:VICTORY_DLSS_MODE = 'quality'
}
$env:VICTORY_TEXTURE_ROOM_PERCENT = if ($useFg) { '80' } else { '86' }

# Display & Pacing
$env:VICTORY_ALLOW_TEARING = '1'
$env:VICTORY_VSYNC = '0'
$env:VICTORY_FRAME_INTERVAL_MS = '16.667'
$env:VICTORY_BORDERLESS = '1'

# Graphics integrity (no downgrade) + RDNA 4 / AMD skip-pipelines
$env:VICTORY_AMBIENT = '0.8'
$env:VICTORY_AMBIENT_AIR = '1.5'
$env:VICTORY_AMBIENT_SPECULAR = '1'
$env:VICTORY_EARLY_DEPTH = '1'
$env:VICTORY_LEAVE_OUT = '02384a60fda6f2d0,731a39171b568298,240cb516c1af0bc3'

# 16 GB RAM safe residency, ReBAR window mapping, texture queue & 180s watchdog
$env:VICTORY_RESIDENCY = '1'
$env:VICTORY_ALLOCATOR_TRIM = '1'
$env:VICTORY_LIST_POOL_IDLE_S = '15'
$env:VICTORY_LATE_WAIT_LISTS = '128'
$env:VICTORY_WAIT_RESIDENT = 'textures'
$env:VICTORY_WATCHDOG_SECS = '180'
$env:VICTORY_PIPELINE_BOOK = '1'
$env:VICTORY_PIPELINE_WORKERS = "$workers"
$env:VICTORY_SCREEN_WAIT_MS = '1500'
$env:VICTORY_PIPELINE_WAIT_MS = '100'
if ($windowsBarMb -gt 0) {
    $env:VICTORY_WINDOWS_BAR_MB = "$windowsBarMb"
}
$env:VICTORY_THIN = '1'
$env:VICTORY_THIN_THREADS = "$workers"
$env:VICTORY_JOIN_PARTS = '8'
$env:VICTORY_RELAY = '2'
$env:VICTORY_RELAY_COPY = '1'
$env:VICTORY_WIDE_BACK = '1'
$env:VICTORY_CARD_REHASH_RUNS = '1'
$env:VICTORY_JOIN_COPIES = '1'
$env:VICTORY_CARD_STEPS = '2'
$env:VICTORY_CARD_AWAKE = '1'
$env:VICTORY_CARD_BUFFERS_MIN_KB = '64'
$env:VICTORY_INDIRECT_WINDOW = '1'
$env:VICTORY_INDIRECT_BATCH = '2'
$env:VICTORY_UPLOAD_AHEAD = '1'
$env:VICTORY_SHOW_AFTER = '1'
$env:VICTORY_MAP_THREADS = '1'
$env:VICTORY_TEXSPK_PASS_MS = '24'
$env:VICTORY_PASSES_HOT = '1'
$env:VICTORY_HELPER_PRIORITY = '1'
$env:VICTORY_WC_NO_BACK = '1'
$env:VICTORY_WC_NO_BACK_MIN_KB = '1024'
$env:VICTORY_SOFT_VIEWS = 'copies'
$env:VICTORY_TEXTURE_POOL = '1'
$env:VICTORY_RIPE_BLOCKS = '0'
$env:VICTORY_TEXTURE_NO_WAIT = '1'
$env:VICTORY_TEXTURE_CATCHUP = '1'
$env:VICTORY_TEXTURE_STAGE_MS = '32'
$env:VICTORY_LEVELS_ON_DEMAND = '0'
$env:VICTORY_PRELUDE_UPLOADS = '1'
$env:VICTORY_SHOW_NEW_LATER = '1'
$env:VICTORY_POOL_SMALL = '0'
$env:VICTORY_TABLED_REREAD = '1'
$env:VICTORY_QUEUE_HOST_TEXTURES = '0'
$env:VICTORY_HEAP_SYNC_FIRST = '1'
$env:VICTORY_SYNC_IN_PLACE = '1'
$env:VICTORY_SPANS_QUICK = '1'
$env:VICTORY_SYNC_FINE = '1'
$env:VICTORY_HEAP_SYNC_AT_SUBMIT = '1'

# Controls & Virtual Gamepad fallback
$env:VICTORY_KBM_PC = '1'
$env:VICTORY_ONE_PAD = '1'

$logFile = Join-Path $LogsDir 'latest.log'
Write-Host '========================================================================='
Write-Host " GTA VI - VIctory-NVIDIA-AMD Portable ($Mode / $console)"
Write-Host " GPU: $gpuName ($vramMb MB VRAM) | RAM: $ramGb GB | ReBAR: $windowsBarMb MB"
Write-Host " Game: $foundExe ($storageLabel)"
Write-Host " Cache: $CacheDir | Log: $logFile"
Write-Host ' Hotkeys: F1 = Settings | F2 / ~ = Mouse-look | F3 = Live HUD | F11 = Fullscreen'
Write-Host ' Pad fallback: Enter = A | Backspace = B | WASD = Move | IJKL = Camera'
Write-Host '========================================================================='

$cmdLine = "`"$Runner`" run `"$foundExe`" --console $console --execute > `"$logFile`" 2>&1"
cmd.exe /d /s /c $cmdLine
$rc = $LASTEXITCODE
if ($rc -ne 0) {
    Write-Host ''
    Write-Host "VIctory exited with code $rc. Check $logFile" -ForegroundColor Red
}
exit $rc
