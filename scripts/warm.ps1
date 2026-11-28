param(
    [int]$Limit = 0,
    [switch]$Used,
    [switch]$Book,
    [switch]$Check,
    [int]$Jobs = 0,
    [string]$GameExe = '',
    [ValidateSet('balanced', 'performance', 'low-gpu')]
    [string]$GpuMode = 'balanced',
    [string]$ConfigPath = 'victory-config.json',
    [switch]$Headless,
    [switch]$SkipBook,
    [switch]$NoWait
)

$ErrorActionPreference = 'Continue'
$Root = Split-Path -Parent $PSScriptRoot
$Runner = Join-Path $Root 'victory-nvidia-amd.exe'
$FfxDir = Join-Path $Root 'ffx'
$Cache = Join-Path $Root 'cache'
$DataDir = Join-Path $Root 'data'
$Logs = Join-Path $Root 'logs'
$TmpDir = Join-Path $Root 'tmp'
$GamePathFile = Join-Path $Root 'game-path.txt'
$ConfigFile = Join-Path $Root $ConfigPath

if (-not (Test-Path -LiteralPath $Runner)) {
    Write-Host "ERROR: victory-nvidia-amd.exe not found: $Runner" -ForegroundColor Red
    exit 2
}

$null = New-Item -ItemType Directory -Force $Cache, $DataDir, $Logs, $TmpDir

# Load configuration module
$ConfigModule = Join-Path $PSScriptRoot 'config.psm1'
if (Test-Path -LiteralPath $ConfigModule) {
    Import-Module -Name $ConfigModule -Force
} else {
    Write-Host "WARNING: Config module not found at $ConfigModule, using built-in defaults" -ForegroundColor Yellow
}

$pipelinesDir = Join-Path $Cache 'pipelines'
$known = Join-Path $pipelinesDir 'known-pipelines.bin'
$complete = Join-Path $pipelinesDir 'warm-complete.txt'

function Get-WarmState([string]$RunnerPath) {
    $build = Get-Item -LiteralPath $RunnerPath
    $drivers = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | ForEach-Object { $_.DriverVersion } | Sort-Object) -join ','
    '{0} {1} {2}' -f $build.LastWriteTimeUtc.Ticks, $build.Length, $drivers
}

function Test-WarmState([string]$RunnerPath, [string]$CachePath) {
    $comp = Join-Path $CachePath 'pipelines\warm-complete.txt'
    $kn = Join-Path $CachePath 'pipelines\known-pipelines.bin'
    $st = Get-WarmState $RunnerPath
    if ((Test-Path -LiteralPath $comp) -and (Get-Content -LiteralPath $comp -TotalCount 1) -eq $st) {
        return $true
    }
    if ((Test-Path -LiteralPath $kn) -and (Get-Item -LiteralPath $kn).Length -ge 1MB) {
        $said = & $RunnerPath warm --limit 1 2>&1
        if ($LASTEXITCODE -eq 0 -and ($said -join ' ') -match '; 0 to make') {
            $null = New-Item -ItemType Directory -Force (Split-Path -Parent $comp)
            Set-Content -LiteralPath $comp $st
            return $true
        }
    }
    return $false
}

if ($Check) {
    if (Test-WarmState $Runner $Cache) { exit 0 } else { exit 1 }
}

$mine = (Get-Item -LiteralPath $Runner).FullName
if (Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $mine }) {
    Write-Host 'error: the title (or another warm) is running: close it first.' -ForegroundColor Yellow
    exit 2
}

function Find-GameForBook([string]$ExplicitArg) {
    $cands = New-Object Collections.Generic.List[string]
    if ($ExplicitArg) { $cands.Add($ExplicitArg.Trim().Trim('"')) }
    if ($env:VICTORY_GAME_EXE) { $cands.Add($env:VICTORY_GAME_EXE.Trim().Trim('"')) }
    if (Test-Path -LiteralPath $GamePathFile) {
        $f = Get-Content -LiteralPath $GamePathFile -ErrorAction SilentlyContinue | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') } | Select-Object -First 1
        if ($f) { $cands.Add($f.Trim('"')) }
    }
    $cands.Add((Join-Path $Root 'game_scarlett_master.exe'))
    foreach ($d in @('C:', 'D:', 'E:', 'F:', 'G:')) {
        if (-not (Test-Path -LiteralPath "$d\")) { continue }
        foreach ($rel in @('GTA6.Xbox.v1.0.2.1-CYBERLEEK', 'GTA6', 'Games\GTA6.Xbox.v1.0.2.1-CYBERLEEK', 'Games\GTA6', 'My Games\Series X\GTA6.Xbox.v1.0.2.1-CYBERLEEK')) {
            $cands.Add("$d\$rel\game_scarlett_master.exe")
        }
    }
    foreach ($c in $cands) {
        if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) { return (Resolve-Path -LiteralPath $c).Path }
    }
    Write-Host 'game_scarlett_master.exe is needed once to record the pipeline list (step 1 of 2).'
    $u = (Read-Host 'Paste path to game_scarlett_master.exe').Trim().Trim('"')
    if ($u -and (Test-Path -LiteralPath $u -PathType Leaf)) {
        $full = (Resolve-Path -LiteralPath $u).Path
        Set-Content -LiteralPath $GamePathFile $full -Encoding UTF8
        return $full
    }
    return $null
}

function Get-BookBytes {
    if (Test-Path -LiteralPath $known) { (Get-Item -LiteralPath $known).Length } else { 0 }
}

# Hardware detection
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

$driveLetter = 'C:'
if ($GameExe) { $driveLetter = $GameExe.Substring(0, 1).ToUpperInvariant() + ':' }
elseif ($env:VICTORY_GAME_EXE) { $driveLetter = $env:VICTORY_GAME_EXE.Substring(0, 1).ToUpperInvariant() + ':' }

$isHdd = $false
try {
    $part = Get-Partition -DriveLetter $driveLetter.TrimEnd(':') -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($part) {
        $disk = Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DeviceId -eq "$($part.DiskNumber)" } | Select-Object -First 1
        if ($disk -and $disk.MediaType -eq 'HDD') { $isHdd = $true }
    }
} catch {}

# Load configuration with hardware-aware defaults
$hwInfo = @{
    VramMb = $vramMb
    RamGb = $ramGb
    Cores = $cores
    Workers = [Math]::Max(2, [Math]::Min(6, [int][Math]::Floor($cores / 2)))
    IsHdd = $isHdd
    WindowsBarMb = if ($vramMb -ge 14000) { 3072 } elseif ($vramMb -ge 9500) { 1024 } else { 0 }
}
$config = @{ gpuMode = $GpuMode }
if (Test-Path Function:\Load-Config) {
    $config = Load-Config -ConfigPath $ConfigFile -Overrides $hwInfo
    $config.gpuMode = $GpuMode  # Command line overrides config file
} else {
    # Fallback: use built-in Get-DefaultConfig logic
    $config = @{
        textureRoomPercent = if ($vramMb -ge 14000) { 80 } elseif ($vramMb -ge 10000) { 75 } elseif ($vramMb -ge 8000) { 70 } else { 65 }
        pipelineWorkers = [Math]::Max(2, [Math]::Min(6, [int][Math]::Floor($cores / 2)))
        thinThreads = [Math]::Max(2, [Math]::Min(6, [int][Math]::Floor($cores / 2)))
        joinParts = if ($vramMb -ge 14000) { 8 } elseif ($vramMb -ge 10000) { 6 } elseif ($vramMb -ge 8000) { 5 } else { 4 }
        dstorageWorkers = if ($isHdd) { 4 } else { 6 }
        frameGen = $false  # No frame gen during warmup
        upscaleMode = 'quality'
        console = 'series-s'
        native1440p = $false
        allowTearing = $true
        vsync = $false
        borderless = $true
        frameIntervalMs = 16.667
        residency = $true
        allocatorTrim = $true
        listPoolIdleS = 15
        lateWaitLists = 128
        waitResident = 'textures'
        watchdogSecs = 180
        pipelineBook = $true
        thin = $true
        relay = 2
        relayCopy = $true
        wideBack = $true
        cardRehashRuns = 1
        joinCopies = 1
        cardSteps = 2
        cardAwake = $true
        cardBuffersMinKb = 64
        indirectWindow = $true
        indirectBatch = 2
        uploadAhead = $true
        showAfter = $true
        mapThreads = 1
        texspkPassMs = 24
        passesHot = $true
        helperPriority = $true
        wcNoBack = $true
        wcNoBackMinKb = 1024
        softViews = 'copies'
        texturePool = $true
        ripeBlocks = 0
        textureNoWait = $true
        textureCatchup = $true
        textureStageMs = 32
        levelsOnDemand = $false
        preludeUploads = $true
        showNewLater = $true
        poolSmall = $false
        tabledReread = $true
        queueHostTextures = $false
        heapSyncFirst = $true
        syncInPlace = $true
        spansQuick = $true
        syncFine = $true
        heapSyncAtSubmit = $true
        kbmPc = $true
        onePad = $true
        log = 'warn,victory_gpu::host=info,victory_gpu::streamline=info'
        timerLog = $true
        fsrUpscale = $true
        framegenHudless = $true
        dlssMode = 'quality'
        windowsBarMb = if ($vramMb -ge 14000) { 3072 } elseif ($vramMb -ge 9500) { 1024 } else { 0 }
    }
    # Apply GPU mode overrides
    switch ($GpuMode) {
        'low-gpu' {
            $config.textureRoomPercent = [Math]::Min($config.textureRoomPercent, 65)
            $config.pipelineWorkers = 2
            $config.thinThreads = 2
            $config.joinParts = 4
            $config.dstorageWorkers = 3
        }
        'performance' {
            $config.textureRoomPercent = [Math]::Min($config.textureRoomPercent + 5, 86)
            $config.pipelineWorkers = [Math]::Min($config.pipelineWorkers + 1, 6)
            $config.thinThreads = [Math]::Min($config.thinThreads + 1, 6)
            $config.joinParts = [Math]::Min($config.joinParts + 2, 8)
        }
    }
}

# Step 1: Book pipelines (unless skipped or already booked)
if (-not $SkipBook -and (Get-BookBytes) -lt 1MB) {
    $Exe = Find-GameForBook $GameExe
    if (-not $Exe) {
        Write-Host 'ERROR: game_scarlett_master.exe not found for step 1 (book).' -ForegroundColor Red
        exit 2
    }
    Write-Host '== step 1 of 2: recording pipeline list'
    if ($Headless) {
        Write-Host '   Headless mode: no game window will be shown.'
    } else {
        Write-Host '   The title starts once (~5 min) to record its pipelines, then closes.'
        Write-Host '   Leave its window alone: Enter is pressed automatically.'
    }

    # Export warmup config to environment
    if (Test-Path Function:\Export-ConfigForWarm) {
        $warmParams = @{
            Config    = $config
            GameExe   = $Exe
            CacheDir  = $Cache
            DataDir   = $DataDir
            FfxDir    = $FfxDir
            TmpDir    = $TmpDir
            LogsDir   = $Logs
            IsHdd     = $isHdd
            Book      = $true
        }
        if ($Headless) { $warmParams.Headless = $true }
        $envVars = Export-ConfigForWarm @warmParams
        foreach ($kv in $envVars.GetEnumerator()) {
            Set-Item -Path "Env:$($kv.Key)" -Value $kv.Value -Force
        }
    } else {
        # Fallback inline env var setting
        $env:VICTORY_CACHE_DIR = $Cache
        $env:VICTORY_DATA_DIR = $DataDir
        $env:VICTORY_FIDELITYFX_DIR = $FfxDir
        $env:TEMP = $TmpDir
        $env:TMP = $TmpDir
        $env:VICTORY_PIPELINE_BOOK = '1'
        $env:VICTORY_WAIT_RESIDENT = 'textures'
        $env:VICTORY_WATCHDOG_SECS = '180'
        $env:VICTORY_WINDOWS_BAR_MB = if ($vramMb -ge 9500) { '1024' } else { '0' }
        $env:VICTORY_MENU_CONSOLE = 'series-s'
        if (-not $Headless) {
            $env:VICTORY_KEYS = '40:Enter,50:Enter,60:Enter,75:Enter,90:Enter'
        }
        $env:VICTORY_LOG = 'warn,victory_gpu::host=info,victory_gpu::streamline=info'
        $env:VICTORY_TIMER_LOG = '1'
    }

    $procArgs = @('run', "`"$Exe`"", '--console', 'series-s', '--execute')
    if ($Headless) {
        $procArgs += '--headless'
    }

    $title = Start-Process $Runner -ArgumentList $procArgs `
        -WorkingDirectory $Root -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $Logs 'warm-book.txt') `
        -RedirectStandardError (Join-Path $Logs 'warm-book-log.txt')
    $began = Get-Date
    $size = Get-BookBytes
    $changed = $began

    $timeoutSec = if ($Headless) { 180 } else { 300 }
    $idleTimeoutSec = if ($Headless) { 30 } else { 60 }

    try {
        while (-not $title.HasExited) {
            Start-Sleep -Seconds 5
            $now = Get-Date
            $bytes = Get-BookBytes
            if ($bytes -ne $size) { $size = $bytes; $changed = $now }
            $ran = ($now - $began).TotalSeconds
            Write-Host ("`r   {0,3:N0} s, {1:N1} MB written down   " -f $ran, ($size / 1MB)) -NoNewline
            if (($ran -ge $timeoutSec -and ($now - $changed).TotalSeconds -ge $idleTimeoutSec) -or $ran -ge 480) { break }
        }
    } finally {
        Write-Host ''
        if (-not $title.HasExited) {
            Stop-Process -Id $title.Id -Force -ErrorAction SilentlyContinue
            $null = $title.WaitForExit(15000)
        }
        Remove-Item Env:VICTORY_PIPELINE_BOOK, Env:VICTORY_KEYS, Env:VICTORY_WAIT_RESIDENT, Env:VICTORY_WATCHDOG_SECS, Env:VICTORY_WINDOWS_BAR_MB, Env:VICTORY_MENU_CONSOLE -ErrorAction SilentlyContinue
    }
    if ((Get-BookBytes) -lt 1MB) {
        Write-Host "error: step 1 did not record pipelines. Check $Logs\warm-book-log.txt" -ForegroundColor Red
        exit 1
    }
} elseif ($SkipBook) {
    Write-Host '== step 1 of 2: skipped via -SkipBook'
} else {
    Write-Host ("== step 1 of 2: known-pipelines.bin already recorded ({0:N1} MB)." -f ((Get-BookBytes) / 1MB))
}

# Step 2: Compile pipelines
$warmArgs = @('warm')
if ($Used) { $warmArgs += '--used' }
if ($Limit -gt 0) { $warmArgs += @('--limit', "$Limit") }
if ($Jobs -gt 0) { $warmArgs += @('--jobs', "$Jobs") }
$warmArgs += '--library'

Write-Host "== step 2 of 2: compiling host pipelines + packing host-pipelines.bin ($($warmArgs -join ' '))"
Write-Host '   Runs at idle priority; Ctrl+C pauses safely and the next run resumes.'

# Export config for compilation step
if (Test-Path Function:\Export-ConfigForWarm) {
    $warmParams = @{
        Config    = $config
        GameExe   = ''
        CacheDir  = $Cache
        DataDir   = $DataDir
        FfxDir    = $FfxDir
        TmpDir    = $TmpDir
        LogsDir   = $Logs
        IsHdd     = $isHdd
        Headless  = $true
        Used      = $Used
        Limit     = $Limit
        Jobs      = $Jobs
    }
    $envVars = Export-ConfigForWarm @warmParams
    foreach ($kv in $envVars.GetEnumerator()) {
        Set-Item -Path "Env:$($kv.Key)" -Value $kv.Value -Force
    }
} else {
    # Fallback inline
    $env:VICTORY_CACHE_DIR = $Cache
    $env:VICTORY_DATA_DIR = $DataDir
    $env:VICTORY_FIDELITYFX_DIR = $FfxDir
    $env:TEMP = $TmpDir
    $env:TMP = $TmpDir
    $env:VICTORY_LOG = 'warn,victory_gpu::host=info,victory_gpu::streamline=info'
    $env:VICTORY_TIMER_LOG = '1'
}

& $Runner @warmArgs
$code = $LASTEXITCODE

if ($code -eq 0 -and $Limit -eq 0 -and -not $Used) {
    $null = New-Item -ItemType Directory -Force $pipelinesDir
    Set-Content -LiteralPath $complete (Get-WarmState $Runner)
    Write-Host '== warm: ALL DONE! Run Play-VIctory-AMD.cmd to play.' -ForegroundColor Green
} elseif ($code -eq 0) {
    Write-Host '== partial warm + library pack done. Run Warm-VIctory-AMD.cmd without /fast for the full cache.'
} else {
    Write-Host "== warm stopped (exit $code): run Warm-VIctory-AMD.cmd again to resume."
}
exit $code