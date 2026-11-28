param(
    [int]$Limit = 0,
    [switch]$Used,
    [switch]$Book,
    [switch]$Check,
    [int]$Jobs = 0,
    [string]$GameExe = ''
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

if (-not (Test-Path -LiteralPath $Runner)) {
    Write-Host "ERROR: victory-nvidia-amd.exe not found: $Runner" -ForegroundColor Red
    exit 2
}

$null = New-Item -ItemType Directory -Force $Cache, $DataDir, $Logs, $TmpDir
$env:VICTORY_CACHE_DIR = $Cache
$env:VICTORY_DATA_DIR = $DataDir
$env:VICTORY_FIDELITYFX_DIR = $FfxDir
$env:TEMP = $TmpDir
$env:TMP = $TmpDir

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

if ($Book -or (Get-BookBytes) -lt 1MB) {
    $Exe = Find-GameForBook $GameExe
    if (-not $Exe) {
        Write-Host 'ERROR: game_scarlett_master.exe not found for step 1 (book).' -ForegroundColor Red
        exit 2
    }
    Write-Host '== step 1 of 2: the title starts once (~5 min) to record its pipelines, then closes.'
    Write-Host '   Leave its window alone: Enter is pressed automatically.'
    $env:VICTORY_PIPELINE_BOOK = '1'
    $env:VICTORY_WAIT_RESIDENT = 'textures'
    $env:VICTORY_WATCHDOG_SECS = '180'
    $env:VICTORY_WINDOWS_BAR_MB = '1024'
    $env:VICTORY_MENU_CONSOLE = 'series-s'
    $env:VICTORY_KEYS = '40:Enter,50:Enter,60:Enter,75:Enter,90:Enter'

    $title = Start-Process $Runner -ArgumentList 'run', "`"$Exe`"", '--console', 'series-s', '--execute' `
        -WorkingDirectory $Root -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $Logs 'warm-book.txt') `
        -RedirectStandardError (Join-Path $Logs 'warm-book-log.txt')
    $began = Get-Date
    $size = Get-BookBytes
    $changed = $began
    try {
        while (-not $title.HasExited) {
            Start-Sleep -Seconds 5
            $now = Get-Date
            $bytes = Get-BookBytes
            if ($bytes -ne $size) { $size = $bytes; $changed = $now }
            $ran = ($now - $began).TotalSeconds
            Write-Host ("`r   {0,3:N0} s, {1:N1} MB written down   " -f $ran, ($size / 1MB)) -NoNewline
            if (($ran -ge 270 -and ($now - $changed).TotalSeconds -ge 60) -or $ran -ge 480) { break }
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
} else {
    Write-Host ("== step 1 of 2: known-pipelines.bin already recorded ({0:N1} MB)." -f ((Get-BookBytes) / 1MB))
}

$warmArgs = @('warm')
if ($Used) { $warmArgs += '--used' }
if ($Limit -gt 0) { $warmArgs += @('--limit', "$Limit") }
if ($Jobs -gt 0) { $warmArgs += @('--jobs', "$Jobs") }
$warmArgs += '--library'

Write-Host "== step 2 of 2: compiling host pipelines + packing host-pipelines.bin ($($warmArgs -join ' '))"
Write-Host '   Runs at idle priority; Ctrl+C pauses safely and the next run resumes.'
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
