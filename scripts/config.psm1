# VICTORY Configuration Module
# Provides configuration management for VICTORY-NVIDIA-AMD Portable

#region Default Configuration Schema

$script:ConfigDefaults = @{
    # GPU & Performance
    gpuMode               = 'balanced'          # balanced | performance | low-gpu
    textureRoomPercent    = 80                  # 70-86
    pipelineWorkers       = 4                   # 2-6
    thinThreads           = 4                   # 2-6
    joinParts             = 8                   # 4-8
    dstorageWorkers       = 6                   # 4-6
    frameGen              = $true               # true/false
    upscaleMode           = 'quality'           # quality | performance | balanced
    console               = 'series-s'          # series-s | series-x
    native1440p           = $false              # true/false
    windowsBarMb          = 0                   # 0-3072

    # Display & Pacing
    allowTearing          = $true               # true/false
    vsync                 = $false              # true/false
    borderless            = $true               # true/false

    # Memory & Residency
    residency             = $true               # true/false
    allocatorTrim         = $true               # true/false
    watchdogSecs          = 180                 # seconds
    pipelineBook          = $true               # true/false
    thin                  = $true               # true/false

    # Pipeline & Upload
    relay                 = 2                   # int
    relayCopy             = $true               # true/false
    wideBack              = $true               # true/false
    cardRehashRuns        = 1                   # int
    joinCopies            = 1                   # int
    cardSteps             = 2                   # int
    cardAwake             = $true               # true/false
    cardBuffersMinKb      = 64                  # int
    indirectWindow        = $true               # true/false
    indirectBatch         = 2                   # int
    uploadAhead           = $true               # true/false
    showAfter             = $true               # true/false
    mapThreads            = 1                   # int
    texspkPassMs          = 24                  # int
    passesHot             = $true               # true/false
    helperPriority        = $true               # true/false
    wcNoBack              = $true               # true/false
    wcNoBackMinKb         = 1024                # int
    softViews             = 'copies'            # copies | views
    texturePool           = $true               # true/false
    ripeBlocks            = 0                   # int
    textureNoWait         = $true               # true/false
    textureCatchup        = $true               # true/false
    textureStageMs        = 32                  # int
    levelsOnDemand        = $false              # true/false
    preludeUploads        = $true               # true/false
    showNewLater          = $true               # true/false
    poolSmall             = $false              # true/false
    tabledReread          = $true               # true/false
    queueHostTextures     = $false              # true/false
    heapSyncFirst         = $true               # true/false
    syncInPlace           = $true               # true/false
    spansQuick            = $true               # true/false
    syncFine              = $true               # true/false
    heapSyncAtSubmit      = $true               # true/false

    # Controls
    kbmPc                 = $true               # true/false
    onePad                = $true               # true/false
}

$script:ConfigTypeMap = @{
    gpuMode               = 'string'
    textureRoomPercent    = 'int'
    pipelineWorkers       = 'int'
    thinThreads           = 'int'
    joinParts             = 'int'
    dstorageWorkers       = 'int'
    frameGen              = 'bool'
    upscaleMode           = 'string'
    console               = 'string'
    native1440p           = 'bool'
    windowsBarMb          = 'int'
    allowTearing          = 'bool'
    vsync                 = 'bool'
    borderless            = 'bool'
    residency             = 'bool'
    allocatorTrim         = 'bool'
    watchdogSecs          = 'int'
    pipelineBook          = 'bool'
    thin                  = 'bool'
    relay                 = 'int'
    relayCopy             = 'bool'
    wideBack              = 'bool'
    cardRehashRuns        = 'int'
    joinCopies            = 'int'
    cardSteps             = 'int'
    cardAwake             = 'bool'
    cardBuffersMinKb      = 'int'
    indirectWindow        = 'bool'
    indirectBatch         = 'int'
    uploadAhead           = 'bool'
    showAfter             = 'bool'
    mapThreads            = 'int'
    texspkPassMs          = 'int'
    passesHot             = 'bool'
    helperPriority        = 'bool'
    wcNoBack              = 'bool'
    wcNoBackMinKb         = 'int'
    softViews             = 'string'
    texturePool           = 'bool'
    ripeBlocks            = 'int'
    textureNoWait         = 'bool'
    textureCatchup        = 'bool'
    textureStageMs        = 'int'
    levelsOnDemand        = 'bool'
    preludeUploads        = 'bool'
    showNewLater          = 'bool'
    poolSmall             = 'bool'
    tabledReread          = 'bool'
    queueHostTextures     = 'bool'
    heapSyncFirst         = 'bool'
    syncInPlace           = 'bool'
    spansQuick            = 'bool'
    syncFine              = 'bool'
    heapSyncAtSubmit      = 'bool'
    kbmPc                 = 'bool'
    onePad                = 'bool'
}

#endregion

#region Hardware Detection

function Get-HardwareInfo {
    $info = @{
        RamGb     = 16.0
        GpuName   = 'AMD GPU'
        VramMb    = 8192
        Cores     = [Math]::Max(4, [Environment]::ProcessorCount)
        IsHdd     = $false
        DriveLetter = 'C'
    }

    # RAM
    try {
        $cs = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
        if ($cs -and $cs.TotalPhysicalMemory) {
            $info.RamGb = [Math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
        }
    } catch {}

    # GPU VRAM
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
            $info.GpuName = $best.Name
            $info.VramMb = [int]$best.MB
        } elseif ($present.Count -gt 0) {
            $info.GpuName = $present[0].Name
        }
    } catch {}

    # Workers based on CPU cores
    $info.Workers = [Math]::Max(2, [Math]::Min(6, [int][Math]::Floor($info.Cores / 2)))

    # Storage type
    try {
        $part = Get-Partition -DriveLetter $info.DriveLetter -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($part) {
            $disk = Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DeviceId -eq "$($part.DiskNumber)" } | Select-Object -First 1
            if ($disk -and $disk.MediaType -eq 'HDD') { $info.IsHdd = $true }
        }
    } catch {}

    # Windows BAR size
    if ($info.VramMb -ge 14000) { $info.WindowsBarMb = 3072 }
    elseif ($info.VramMb -ge 9500) { $info.WindowsBarMb = 1024 }
    else { $info.WindowsBarMb = 0 }

    return $info
}

#endregion

#region Core Functions

function Get-DefaultConfig {
    [CmdletBinding()]
    param(
        [Parameter()]
        [hashtable]$HardwareInfo = $(Get-HardwareInfo)
    )

    $hw = $HardwareInfo
    $workers = $hw.Workers

    $config = $script:ConfigDefaults.Clone()
    $config.gpuMode            = 'balanced'
    $config.textureRoomPercent = 80
    $config.pipelineWorkers    = $workers
    $config.thinThreads        = $workers
    $config.joinParts          = 8
    $config.dstorageWorkers    = if ($hw.IsHdd) { 4 } else { 6 }
    $config.frameGen           = $true
    $config.upscaleMode        = 'quality'
    $config.console            = 'series-s'
    $config.native1440p        = $false
    $config.windowsBarMb       = $hw.WindowsBarMb
    $config.allowTearing       = $true
    $config.vsync              = $false
    $config.borderless         = $true
    $config.residency          = $true
    $config.allocatorTrim      = $true
    $config.watchdogSecs       = 180
    $config.pipelineBook       = $true
    $config.thin               = $true
    $config.relay              = 2
    $config.relayCopy          = $true
    $config.wideBack           = $true
    $config.cardRehashRuns     = 1
    $config.joinCopies         = 1
    $config.cardSteps          = 2
    $config.cardAwake          = $true
    $config.cardBuffersMinKb   = 64
    $config.indirectWindow     = $true
    $config.indirectBatch      = 2
    $config.uploadAhead        = $true
    $config.showAfter          = $true
    $config.mapThreads         = 1
    $config.texspkPassMs       = 24
    $config.passesHot          = $true
    $config.helperPriority     = $true
    $config.wcNoBack           = $true
    $config.wcNoBackMinKb      = 1024
    $config.softViews          = 'copies'
    $config.texturePool        = $true
    $config.ripeBlocks         = 0
    $config.textureNoWait      = $true
    $config.textureCatchup     = $true
    $config.textureStageMs     = 32
    $config.levelsOnDemand     = $false
    $config.preludeUploads     = $true
    $config.showNewLater       = $true
    $config.poolSmall          = $false
    $config.tabledReread       = $true
    $config.queueHostTextures  = $false
    $config.heapSyncFirst      = $true
    $config.syncInPlace        = $true
    $config.spansQuick         = $true
    $config.syncFine           = $true
    $config.heapSyncAtSubmit   = $true
    $config.kbmPc              = $true
    $config.onePad             = $true

    return $config
}

function Convert-JsonToHashtable($json) {
    $obj = $json | ConvertFrom-Json
    $ht = @{}
    foreach ($prop in $obj.PSObject.Properties) {
        $ht[$prop.Name] = $prop.Value
    }
    return $ht
}

function Convert-ConfigValue($value, $type) {
    switch ($type) {
        'bool' { return $value -match '^(1|true|yes|on)$' }
        'int'  { return [int]$value }
        'float' { return [float]$value }
        default { return $value }
    }
}

function Load-Config {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$ConfigPath = $(Join-Path (Split-Path -Parent $PSScriptRoot) 'victory-config.json'),

        [Parameter()]
        [hashtable]$Overrides = @{}
    )

    $defaultConfig = Get-DefaultConfig
    $config = $defaultConfig.Clone()

    # Load from JSON file if exists
    if (Test-Path -LiteralPath $ConfigPath) {
        try {
            $json = Get-Content -LiteralPath $ConfigPath -Raw -ErrorAction Stop
            $fileConfig = Convert-JsonToHashtable $json
            # Merge: file config overrides defaults
            foreach ($key in $fileConfig.Keys) {
                if ($config.ContainsKey($key) -and $null -ne $fileConfig[$key]) {
                    $config[$key] = $fileConfig[$key]
                }
            }
        } catch {
            $err = $_
            Write-Warning ("Failed to load config from {0}: {1}" -f $ConfigPath, $err)
        }
    }

    # Environment variable overrides (VICTORY_CFG_*)
    $envPrefix = 'VICTORY_CFG_'
    Get-ChildItem "Env:$envPrefix*" -ErrorAction SilentlyContinue | ForEach-Object {
        $key = $_.Name.Substring($envPrefix.Length).ToLowerInvariant()
        # Map env var names to config keys (snake_case to camelCase)
        $map = @{
            'gpu_mode'               = 'gpuMode'
            'texture_room_percent'   = 'textureRoomPercent'
            'pipeline_workers'       = 'pipelineWorkers'
            'thin_threads'           = 'thinThreads'
            'join_parts'             = 'joinParts'
            'dstorage_workers'       = 'dstorageWorkers'
            'frame_gen'              = 'frameGen'
            'upscale_mode'           = 'upscaleMode'
            'console'                = 'console'
            'native_1440p'           = 'native1440p'
            'windows_bar_mb'         = 'windowsBarMb'
            'allow_tearing'          = 'allowTearing'
            'vsync'                  = 'vsync'
            'borderless'             = 'borderless'
            'residency'              = 'residency'
            'allocator_trim'         = 'allocatorTrim'
            'watchdog_secs'          = 'watchdogSecs'
            'pipeline_book'          = 'pipelineBook'
            'thin'                   = 'thin'
            'relay'                  = 'relay'
            'relay_copy'             = 'relayCopy'
            'wide_back'              = 'wideBack'
            'card_rehash_runs'       = 'cardRehashRuns'
            'join_copies'            = 'joinCopies'
            'card_steps'             = 'cardSteps'
            'card_awake'             = 'cardAwake'
            'card_buffers_min_kb'    = 'cardBuffersMinKb'
            'indirect_window'        = 'indirectWindow'
            'indirect_batch'         = 'indirectBatch'
            'upload_ahead'           = 'uploadAhead'
            'show_after'             = 'showAfter'
            'map_threads'            = 'mapThreads'
            'texspk_pass_ms'         = 'texspkPassMs'
            'passes_hot'             = 'passesHot'
            'helper_priority'        = 'helperPriority'
            'wc_no_back'             = 'wcNoBack'
            'wc_no_back_min_kb'      = 'wcNoBackMinKb'
            'soft_views'             = 'softViews'
            'texture_pool'           = 'texturePool'
            'ripe_blocks'            = 'ripeBlocks'
            'texture_no_wait'        = 'textureNoWait'
            'texture_catchup'        = 'textureCatchup'
            'texture_stage_ms'       = 'textureStageMs'
            'levels_on_demand'       = 'levelsOnDemand'
            'prelude_uploads'        = 'preludeUploads'
            'show_new_later'         = 'showNewLater'
            'pool_small'             = 'poolSmall'
            'tabled_reread'          = 'tabledReread'
            'queue_host_textures'    = 'queueHostTextures'
            'heap_sync_first'        = 'heapSyncFirst'
            'sync_in_place'          = 'syncInPlace'
            'spans_quick'            = 'spansQuick'
            'sync_fine'              = 'syncFine'
            'heap_sync_at_submit'    = 'heapSyncAtSubmit'
            'kbm_pc'                 = 'kbmPc'
            'one_pad'                = 'onePad'
        }
        if ($map.ContainsKey($key)) {
            $configKey = $map[$key]
            $value = $_.Value
            $type = $script:ConfigTypeMap[$configKey]
            try {
                $config[$configKey] = Convert-ConfigValue $value $type
            } catch {
                $err = $_
                Write-Warning ("Failed to parse env override {0}={1}: {2}" -f $configKey, $value, $err)
            }
        }
    }

    # Explicit overrides (highest priority)
    foreach ($key in $Overrides.Keys) {
        if ($config.ContainsKey($key)) {
            $config[$key] = $Overrides[$key]
        }
    }

    return $config
}

function Save-Config {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [hashtable]$Config,

        [Parameter()]
        [string]$ConfigPath = $(Join-Path (Split-Path -Parent $PSScriptRoot) 'victory-config.json'),

        [Parameter()]
        [switch]$Pretty = $true
    )

    # Only save user-configurable keys (exclude hardware-derived ones)
    $excludeKeys = @('pipelineWorkers', 'thinThreads', 'joinParts', 'dstorageWorkers', 'windowsBarMb')
    $toSave = @{}
    foreach ($key in $Config.Keys) {
        if ($excludeKeys -notcontains $key -and $script:ConfigDefaults.ContainsKey($key)) {
            $toSave[$key] = $Config[$key]
        }
    }

    $json = if ($Pretty) { $toSave | ConvertTo-Json -Depth 5 } else { $toSave | ConvertTo-Json -Compress -Depth 5 }
    Set-Content -LiteralPath $ConfigPath -Value $json -Encoding UTF8 -Force
}

#endregion

#region Export Functions

function Export-ConfigForPlay {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [hashtable]$Config,

        [Parameter()]
        [ValidateSet('default', 'nofg', 'seriesx')]
        [string]$Mode = 'default',

        [Parameter()]
        [string]$GameExe = ''
    )

    $envVars = @{}

    # Determine console mode
    $console = if ($Mode -eq 'seriesx') { 'series-x' } else { 'series-s' }
    $useFg = ($Mode -ne 'nofg') -and $Config.frameGen

    # Paths
    $root = Split-Path -Parent $PSScriptRoot
    $envVars.VICTORY_GAME_DIR = if ($GameExe) { Split-Path -Parent $GameExe } else { $root }
    $envVars.VICTORY_CACHE_DIR = Join-Path $root 'cache'
    $envVars.VICTORY_DATA_DIR = Join-Path $root 'data'
    $envVars.VICTORY_FIDELITYFX_DIR = Join-Path $root 'ffx'
    $envVars.TEMP = Join-Path $root 'tmp'
    $envVars.TMP = Join-Path $root 'tmp'

    # Storage
    $hw = Get-HardwareInfo
    if ($hw.IsHdd) {
        $envVars.VICTORY_DSTORAGE_IO = 'one'
        $envVars.VICTORY_DSTORAGE_WORKERS = '4'
    } else {
        $envVars.VICTORY_DSTORAGE_IO = 'overlapped'
        $envVars.VICTORY_DSTORAGE_WORKERS = "$($Config.dstorageWorkers)"
    }
    $envVars.VICTORY_DSTORAGE_STAGING_MB = '64'

    # Logging
    $envVars.VICTORY_LOG = 'warn,victory_gpu::host=info,victory_gpu::streamline=info'
    $envVars.VICTORY_TIMER_LOG = '1'

    # Upscaler + Frame Gen
    $envVars.VICTORY_MENU_CONSOLE = $console
    $envVars.VICTORY_FSR_UPSCALE = '1'
    $envVars.VICTORY_FSR_FRAMEGEN = if ($useFg) { '1' } else { '0' }
    $envVars.VICTORY_FRAMEGEN_HUDLESS = '1'

    if ($Mode -eq 'seriesx') {
        $envVars.VICTORY_NATIVE_1440P = if ($Config.native1440p) { '1' } else { '0' }
        $envVars.VICTORY_DLSS_MODE = 'performance'
    } else {
        $envVars.VICTORY_DLSS_MODE = 'quality'
    }

    $envVars.VICTORY_TEXTURE_ROOM_PERCENT = if ($useFg) { '80' } else { "$($Config.textureRoomPercent)" }

    # Display & Pacing
    $envVars.VICTORY_ALLOW_TEARING = if ($Config.allowTearing) { '1' } else { '0' }
    $envVars.VICTORY_VSYNC = if ($Config.vsync) { '1' } else { '0' }
    $envVars.VICTORY_FRAME_INTERVAL_MS = '16.667'
    $envVars.VICTORY_BORDERLESS = if ($Config.borderless) { '1' } else { '0' }

    # Graphics integrity
    $envVars.VICTORY_AMBIENT = '0.8'
    $envVars.VICTORY_AMBIENT_AIR = '1.5'
    $envVars.VICTORY_AMBIENT_SPECULAR = '1'
    $envVars.VICTORY_EARLY_DEPTH = '1'
    $envVars.VICTORY_LEAVE_OUT = '02384a60fda6f2d0,731a39171b568298,240cb516c1af0bc3'

    # Memory & Residency
    $envVars.VICTORY_RESIDENCY = if ($Config.residency) { '1' } else { '0' }
    $envVars.VICTORY_ALLOCATOR_TRIM = if ($Config.allocatorTrim) { '1' } else { '0' }
    $envVars.VICTORY_LIST_POOL_IDLE_S = '15'
    $envVars.VICTORY_LATE_WAIT_LISTS = '128'
    $envVars.VICTORY_WAIT_RESIDENT = 'textures'
    $envVars.VICTORY_WATCHDOG_SECS = "$($Config.watchdogSecs)"
    $envVars.VICTORY_PIPELINE_BOOK = if ($Config.pipelineBook) { '1' } else { '0' }
    $envVars.VICTORY_PIPELINE_WORKERS = "$($Config.pipelineWorkers)"
    $envVars.VICTORY_SCREEN_WAIT_MS = '1500'
    $envVars.VICTORY_PIPELINE_WAIT_MS = '100'
    if ($Config.windowsBarMb -gt 0) {
        $envVars.VICTORY_WINDOWS_BAR_MB = "$($Config.windowsBarMb)"
    }
    $envVars.VICTORY_THIN = if ($Config.thin) { '1' } else { '0' }
    $envVars.VICTORY_THIN_THREADS = "$($Config.thinThreads)"
    $envVars.VICTORY_JOIN_PARTS = "$($Config.joinParts)"
    $envVars.VICTORY_RELAY = "$($Config.relay)"
    $envVars.VICTORY_RELAY_COPY = if ($Config.relayCopy) { '1' } else { '0' }
    $envVars.VICTORY_WIDE_BACK = if ($Config.wideBack) { '1' } else { '0' }
    $envVars.VICTORY_CARD_REHASH_RUNS = "$($Config.cardRehashRuns)"
    $envVars.VICTORY_JOIN_COPIES = "$($Config.joinCopies)"
    $envVars.VICTORY_CARD_STEPS = "$($Config.cardSteps)"
    $envVars.VICTORY_CARD_AWAKE = if ($Config.cardAwake) { '1' } else { '0' }
    $envVars.VICTORY_CARD_BUFFERS_MIN_KB = "$($Config.cardBuffersMinKb)"
    $envVars.VICTORY_INDIRECT_WINDOW = if ($Config.indirectWindow) { '1' } else { '0' }
    $envVars.VICTORY_INDIRECT_BATCH = "$($Config.indirectBatch)"
    $envVars.VICTORY_UPLOAD_AHEAD = if ($Config.uploadAhead) { '1' } else { '0' }
    $envVars.VICTORY_SHOW_AFTER = if ($Config.showAfter) { '1' } else { '0' }
    $envVars.VICTORY_MAP_THREADS = "$($Config.mapThreads)"
    $envVars.VICTORY_TEXSPK_PASS_MS = "$($Config.texspkPassMs)"
    $envVars.VICTORY_PASSES_HOT = if ($Config.passesHot) { '1' } else { '0' }
    $envVars.VICTORY_HELPER_PRIORITY = if ($Config.helperPriority) { '1' } else { '0' }
    $envVars.VICTORY_WC_NO_BACK = if ($Config.wcNoBack) { '1' } else { '0' }
    $envVars.VICTORY_WC_NO_BACK_MIN_KB = "$($Config.wcNoBackMinKb)"
    $envVars.VICTORY_SOFT_VIEWS = $Config.softViews
    $envVars.VICTORY_TEXTURE_POOL = if ($Config.texturePool) { '1' } else { '0' }
    $envVars.VICTORY_RIPE_BLOCKS = "$($Config.ripeBlocks)"
    $envVars.VICTORY_TEXTURE_NO_WAIT = if ($Config.textureNoWait) { '1' } else { '0' }
    $envVars.VICTORY_TEXTURE_CATCHUP = if ($Config.textureCatchup) { '1' } else { '0' }
    $envVars.VICTORY_TEXTURE_STAGE_MS = "$($Config.textureStageMs)"
    $envVars.VICTORY_LEVELS_ON_DEMAND = if ($Config.levelsOnDemand) { '1' } else { '0' }
    $envVars.VICTORY_PRELUDE_UPLOADS = if ($Config.preludeUploads) { '1' } else { '0' }
    $envVars.VICTORY_SHOW_NEW_LATER = if ($Config.showNewLater) { '1' } else { '0' }
    $envVars.VICTORY_POOL_SMALL = if ($Config.poolSmall) { '1' } else { '0' }
    $envVars.VICTORY_TABLED_REREAD = if ($Config.tabledReread) { '1' } else { '0' }
    $envVars.VICTORY_QUEUE_HOST_TEXTURES = if ($Config.queueHostTextures) { '1' } else { '0' }
    $envVars.VICTORY_HEAP_SYNC_FIRST = if ($Config.heapSyncFirst) { '1' } else { '0' }
    $envVars.VICTORY_SYNC_IN_PLACE = if ($Config.syncInPlace) { '1' } else { '0' }
    $envVars.VICTORY_SPANS_QUICK = if ($Config.spansQuick) { '1' } else { '0' }
    $envVars.VICTORY_SYNC_FINE = if ($Config.syncFine) { '1' } else { '0' }
    $envVars.VICTORY_HEAP_SYNC_AT_SUBMIT = if ($Config.heapSyncAtSubmit) { '1' } else { '0' }

    # Controls
    $envVars.VICTORY_KBM_PC = if ($Config.kbmPc) { '1' } else { '0' }
    $envVars.VICTORY_ONE_PAD = if ($Config.onePad) { '1' } else { '0' }

    return $envVars
}

function Export-ConfigForWarm {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [hashtable]$Config,

        [Parameter()]
        [switch]$Used,

        [Parameter()]
        [switch]$Book,

        [Parameter()]
        [int]$Limit = 0,

        [Parameter()]
        [int]$Jobs = 0,

        [Parameter()]
        [string]$GameExe = '',

        [Parameter()]
        [string]$CacheDir = '',

        [Parameter()]
        [string]$DataDir = '',

        [Parameter()]
        [string]$FfxDir = '',

        [Parameter()]
        [string]$TmpDir = '',

        [Parameter()]
        [string]$LogsDir = '',

        [Parameter()]
        [bool]$IsHdd = $false,

        [Parameter()]
        [switch]$Headless
    )

    $envVars = @{}

    $root = Split-Path -Parent $PSScriptRoot

    # Paths
    $envVars.VICTORY_CACHE_DIR = if ($CacheDir) { $CacheDir } else { Join-Path $root 'cache' }
    $envVars.VICTORY_DATA_DIR = if ($DataDir) { $DataDir } else { Join-Path $root 'data' }
    $envVars.VICTORY_FIDELITYFX_DIR = if ($FfxDir) { $FfxDir } else { Join-Path $root 'ffx' }
    $envVars.TEMP = if ($TmpDir) { $TmpDir } else { Join-Path $root 'tmp' }
    $envVars.TMP = if ($TmpDir) { $TmpDir } else { Join-Path $root 'tmp' }

    # Storage
    if ($IsHdd) {
        $envVars.VICTORY_DSTORAGE_IO = 'one'
        $envVars.VICTORY_DSTORAGE_WORKERS = '4'
    } else {
        $envVars.VICTORY_DSTORAGE_IO = 'overlapped'
        $envVars.VICTORY_DSTORAGE_WORKERS = "$($Config.dstorageWorkers)"
    }
    $envVars.VICTORY_DSTORAGE_STAGING_MB = '64'

    # Logging
    $envVars.VICTORY_LOG = 'warn,victory_gpu::host=info,victory_gpu::streamline=info'
    $envVars.VICTORY_TIMER_LOG = '1'

    # Book mode settings
    if ($Book -or -not (Test-Path -LiteralPath (Join-Path $root 'cache\pipelines\known-pipelines.bin'))) {
        $envVars.VICTORY_PIPELINE_BOOK = '1'
        $envVars.VICTORY_WAIT_RESIDENT = 'textures'
        $envVars.VICTORY_WATCHDOG_SECS = '180'
        $envVars.VICTORY_WINDOWS_BAR_MB = '1024'
        $envVars.VICTORY_MENU_CONSOLE = 'series-s'
        if (-not $Headless) {
            $envVars.VICTORY_KEYS = '40:Enter,50:Enter,60:Enter,75:Enter,90:Enter'
        }
    }

    return $envVars
}

#endregion

#region Public Helper Functions

function Get-Config {
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$ConfigPath,

        [Parameter()]
        [hashtable]$Overrides
    )
    return Load-Config -ConfigPath $ConfigPath -Overrides $Overrides
}

function Set-Config {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [hashtable]$Config,

        [Parameter()]
        [string]$ConfigPath
    )
    Save-Config -Config $Config -ConfigPath $ConfigPath
}

function New-Config {
    [CmdletBinding()]
    param(
        [Parameter()]
        [hashtable]$HardwareInfo
    )
    return Get-DefaultConfig -HardwareInfo $HardwareInfo
}

#endregion

Export-ModuleMember -Function @(
    'Load-Config',
    'Save-Config',
    'Get-DefaultConfig',
    'Export-ConfigForPlay',
    'Export-ConfigForWarm',
    'Get-Config',
    'Set-Config',
    'New-Config',
    'Get-HardwareInfo'
)