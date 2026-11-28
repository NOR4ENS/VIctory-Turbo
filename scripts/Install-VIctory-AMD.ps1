<#
.SYNOPSIS
    Unified installer for VIctory-NVIDIA-AMD Portable GTA VI Launcher
.DESCRIPTION
    Sets up everything needed to run the launcher: directories, shortcuts,
    configuration, and optional components.
.NOTES
    Run from the repository root or from the scripts folder.
    Requires PowerShell 5.1+ (built into Windows 10/11)
#>

param(
    [Alias('d')]
    [switch]$DesktopShortcut,

    [Alias('s')]
    [switch]$StartMenuShortcut,

    [Alias('w')]
    [switch]$AutoWarm,

    [Alias('n')]
    [switch]$NoFfx,

    [Alias('g')]
    [string]$GamePath,

    [ValidateSet('balanced', 'performance', 'low-gpu')]
    [Alias('lg')]
    [string]$DefaultGpuMode = 'balanced',

    [Alias('f')]
    [switch]$Force,

    [Alias('u')]
    [switch]$Uninstall,

    [Alias('c')]
    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'

# Determine root directory
$ScriptRoot = Split-Path -Parent $PSScriptRoot
$Root = if (Test-Path (Join-Path $ScriptRoot 'victory-nvidia-amd.exe')) { $ScriptRoot }
        elseif (Test-Path (Join-Path $PSScriptRoot '..\victory-nvidia-amd.exe')) { Split-Path -Parent $PSScriptRoot }
        else { $PSScriptRoot }

Write-Host '========================================================================='
Write-Host ' VIctory-NVIDIA-AMD Portable - Unified Installer'
Write-Host '========================================================================='
Write-Host " Install root: $Root"
Write-Host ''

# Check PowerShell version
$psVersion = $PSVersionTable.PSVersion.Major
if ($psVersion -lt 5) {
    Write-Host 'ERROR: PowerShell 5.1+ required. Current version: ' $PSVersionTable.PSVersion -ForegroundColor Red
    exit 1
}

# Check if running as admin (for shortcuts to All Users)
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

function Test-Dependencies {
    Write-Host 'Checking dependencies...' -ForegroundColor Cyan
    $missing = @()

    # Check for victory-nvidia-amd.exe
    $runner = Join-Path $Root 'victory-nvidia-amd.exe'
    if (-not (Test-Path -LiteralPath $runner)) {
        $missing += "victory-nvidia-amd.exe not found in $Root"
    }

    # Check for ffx directory
    $ffxDir = Join-Path $Root 'ffx'
    if (-not $NoFfx) {
        if (-not (Test-Path -LiteralPath $ffxDir)) {
            $missing += "ffx directory not found in $Root (use -NoFfx to skip)"
        } elseif (-not (Get-ChildItem -LiteralPath $ffxDir -Filter '*.dll' -ErrorAction SilentlyContinue)) {
            $missing += "ffx directory exists but contains no DLLs (use -NoFfx to skip)"
        }
    }

    # Check for game executable if path provided
    if ($GamePath) {
        $gameExe = if (Test-Path -LiteralPath $GamePath -PathType Container) {
            Join-Path $GamePath 'game_scarlett_master.exe'
        } else { $GamePath }
        if (-not (Test-Path -LiteralPath $gameExe -PathType Leaf)) {
            $missing += "Game executable not found at: $gameExe"
        }
    }

    if ($missing.Count -gt 0) {
        Write-Host 'Missing dependencies:' -ForegroundColor Red
        $missing | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
        return $false
    }

    Write-Host 'All dependencies satisfied.' -ForegroundColor Green
    return $true
}

function Create-Directories {
    Write-Host 'Creating directories...' -ForegroundColor Cyan
    $dirs = @(
        Join-Path $Root 'cache'
        Join-Path $Root 'data'
        Join-Path $Root 'logs'
        Join-Path $Root 'tmp'
        Join-Path $Root 'pipelines'
    )
    foreach ($dir in $dirs) {
        $null = New-Item -ItemType Directory -Force -Path $dir
        Write-Host "  Created: $dir"
    }
}

function Setup-Config {
    Write-Host 'Setting up configuration...' -ForegroundColor Cyan
    $configExample = Join-Path $Root 'victory-config.json.example'
    $configFile = Join-Path $Root 'victory-config.json'

    if (-not (Test-Path -LiteralPath $configFile) -or $Force) {
        if (Test-Path -LiteralPath $configExample) {
            Copy-Item -LiteralPath $configExample -Destination $configFile -Force
            Write-Host "  Created $configFile from example"
        } else {
            Write-Host "  WARNING: victory-config.json.example not found" -ForegroundColor Yellow
        }
    } else {
        Write-Host "  $configFile already exists (use -Force to overwrite)"
    }

    # Save game path if provided
    if ($GamePath) {
        $gameExe = if (Test-Path -LiteralPath $GamePath -PathType Container) {
            Join-Path $GamePath 'game_scarlett_master.exe'
        } else { $GamePath }
        $gamePathFile = Join-Path $Root 'game-path.txt'
        Set-Content -LiteralPath $gamePathFile $gameExe -Encoding UTF8
        Write-Host "  Saved game path to game-path.txt"
    }

    # Update default GPU mode in config
    if (Test-Path -LiteralPath $configFile) {
        try {
            $json = Get-Content -LiteralPath $configFile -Raw | ConvertFrom-Json
            $json.gpuMode = $DefaultGpuMode
            $json | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $configFile -Encoding UTF8
            Write-Host "  Set default GPU mode to: $DefaultGpuMode"
        } catch {
            Write-Host "  WARNING: Could not update GPU mode in config" -ForegroundColor Yellow
        }
    }
}

function Create-Shortcuts {
    Write-Host 'Creating shortcuts...' -ForegroundColor Cyan

    $playScript = Join-Path $Root 'scripts\play.ps1'
    $warmScript = Join-Path $Root 'scripts\warm.ps1'
    $iconFile = Join-Path $Root 'victory-nvidia-amd.exe' # Use exe as icon source

    $shortcuts = @()

    if ($DesktopShortcut -or $StartMenuShortcut) {
        # Determine target directories
        $targets = @()
        if ($DesktopShortcut) {
            $desk = [Environment]::GetFolderPath('Desktop')
            $targets += @{ Name = 'Desktop'; Path = $desk; AllUsers = $false }
            if ($isAdmin) {
                $publicDesk = [Environment]::GetFolderPath('CommonDesktopDirectory')
                $targets += @{ Name = 'Public Desktop'; Path = $publicDesk; AllUsers = $true }
            }
        }
        if ($StartMenuShortcut) {
            $startMenu = [Environment]::GetFolderPath('StartMenu')
            $targets += @{ Name = 'Start Menu'; Path = Join-Path $startMenu 'Programs\VIctory-NVIDIA-AMD'; AllUsers = $false }
            if ($isAdmin) {
                $commonStart = [Environment]::GetFolderPath('CommonStartMenu')
                $targets += @{ Name = 'Common Start Menu'; Path = Join-Path $commonStart 'Programs\VIctory-NVIDIA-AMD'; AllUsers = $true }
            }
        }

        foreach ($target in $targets) {
            $null = New-Item -ItemType Directory -Force -Path $target.Path -ErrorAction SilentlyContinue

            # Play shortcut
            $playLnk = Join-Path $target.Path 'Play GTA VI (VIctory AMD).lnk'
            $warmLnk = Join-Path $target.Path 'Warmup GTA VI (VIctory AMD).lnk'
            $configLnk = Join-Path $target.Path 'VIctory AMD Settings.lnk'

            $shell = New-Object -ComObject WScript.Shell

            # Play shortcut
            $s = $shell.CreateShortcut($playLnk)
            $s.TargetPath = 'powershell.exe'
            $s.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$playScript`""
            $s.IconLocation = "$iconFile,0"
            $s.WorkingDirectory = $Root
            $s.Description = 'Launch GTA VI with VIctory AMD optimizations'
            $s.Save()
            $shortcuts += $playLnk
            Write-Host "  Created: $playLnk"

            # Warmup shortcut
            $s = $shell.CreateShortcut($warmLnk)
            $s.TargetPath = 'powershell.exe'
            $s.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$warmScript`""
            $s.IconLocation = "$iconFile,0"
            $s.WorkingDirectory = $Root
            $s.Description = 'Compile shader pipelines for GTA VI'
            $s.Save()
            $shortcuts += $warmLnk
            Write-Host "  Created: $warmLnk"

            # Config shortcut (opens config in notepad)
            $s = $shell.CreateShortcut($configLnk)
            $s.TargetPath = 'notepad.exe'
            $s.Arguments = "`"$(Join-Path $Root 'victory-config.json')`""
            $s.IconLocation = 'notepad.exe,0'
            $s.WorkingDirectory = $Root
            $s.Description = 'Edit VIctory AMD configuration'
            $s.Save()
            $shortcuts += $configLnk
            Write-Host "  Created: $configLnk"
        }
    }
}

function Register-Uninstaller {
    Write-Host 'Registering uninstaller...' -ForegroundColor Cyan
    $uninstallScript = Join-Path $Root 'scripts\Uninstall-VIctory-AMD.ps1'

    $uninstallContent = @"
param(
    [switch]\$Force
)

\$ErrorActionPreference = 'Continue'
\$Root = '$Root'.Replace('\', '\\')

Write-Host 'Uninstalling VIctory-NVIDIA-AMD Portable...'

# Remove shortcuts
\$locations = @(
    [Environment]::GetFolderPath('Desktop'),
    [Environment]::GetFolderPath('CommonDesktopDirectory'),
    Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs\VIctory-NVIDIA-AMD',
    Join-Path ([Environment]::GetFolderPath('CommonStartMenu')) 'Programs\VIctory-NVIDIA-AMD'
)

foreach (\$loc in \$locations) {
    if (Test-Path -LiteralPath \$loc) {
        Get-ChildItem -LiteralPath \$loc -Filter '*VIctory*' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    }
}

# Remove generated files (keep source)
\$generated = @(
    Join-Path \$Root 'victory-config.json',
    Join-Path \$Root 'game-path.txt',
    Join-Path \$Root 'cache',
    Join-Path \$Root 'data',
    Join-Path \$Root 'logs',
    Join-Path \$Root 'tmp',
    Join-Path \$Root 'pipelines'
)

foreach (\$item in \$generated) {
    if (Test-Path -LiteralPath \$item) {
        Remove-Item -LiteralPath \$item -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "Removed: \$item"
    }
}

Write-Host 'Uninstall complete. Source files in' \$Root 'were preserved.'
Write-Host 'To fully remove, delete the folder:' \$Root
"@

    Set-Content -LiteralPath $uninstallScript $uninstallContent -Encoding UTF8
    Write-Host "  Created uninstaller: $uninstallScript"

    # Add to Windows uninstall list (requires admin)
    if ($isAdmin) {
        try {
            $uninstallKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\VIctory-NVIDIA-AMD'
            $null = New-Item -Path $uninstallKey -Force -ErrorAction SilentlyContinue
            Set-ItemProperty -Path $uninstallKey -Name 'DisplayName' -Value 'VIctory-NVIDIA-AMD Portable'
            Set-ItemProperty -Path $uninstallKey -Name 'DisplayVersion' -Value '1.0.0'
            Set-ItemProperty -Path $uninstallKey -Name 'Publisher' -Value 'VIctory Team'
            Set-ItemProperty -Path $uninstallKey -Name 'UninstallString' -Value "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$uninstallScript`""
            Set-ItemProperty -Path $uninstallKey -Name 'QuietUninstallString' -Value "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$uninstallScript`" -Force"
            Set-ItemProperty -Path $uninstallKey -Name 'NoModify' -Value 1
            Set-ItemProperty -Path $uninstallKey -Name 'NoRepair' -Value 1
            Write-Host '  Registered in Windows Programs & Features'
        } catch {
            Write-Host '  WARNING: Could not register uninstaller (admin required)' -ForegroundColor Yellow
        }
    }
}

function Run-AutoWarm {
    Write-Host 'Running automatic warmup...' -ForegroundColor Cyan
    $warmScript = Join-Path $Root 'scripts\warm.ps1'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $warmScript -Headless -SkipBook
    $code = $LASTEXITCODE
    if ($code -eq 0) {
        Write-Host 'Auto-warmup completed successfully!' -ForegroundColor Green
    } else {
        Write-Host "Auto-warmup exited with code $code (you can run it manually later)" -ForegroundColor Yellow
    }
}

function Show-Summary {
    Write-Host ''
    Write-Host '========================================================================='
    Write-Host ' INSTALLATION COMPLETE'
    Write-Host '========================================================================='
    Write-Host " Root folder: $Root"
    Write-Host ''
    Write-Host ' To play:'
    Write-Host '   Double-click: Play GTA VI (VIctory AMD).lnk'
    Write-Host '   Or run: powershell -ExecutionPolicy Bypass -File scripts\play.ps1'
    Write-Host ''
    Write-Host ' To warmup (compile shaders):'
    Write-Host '   Double-click: Warmup GTA VI (VIctory AMD).lnk'
    Write-Host '   Or run: powershell -ExecutionPolicy Bypass -File scripts\warm.ps1'
    Write-Host ''
    Write-Host ' To configure:'
    Write-Host '   Double-click: VIctory AMD Settings.lnk'
    Write-Host '   Or edit: victory-config.json'
    Write-Host ''
    Write-Host ' GPU Modes: -GpuMode balanced|performance|low-gpu'
    Write-Host '   low-gpu  = Reduced VRAM usage, no frame gen, fewer workers'
    Write-Host '   balanced = Hardware-aware defaults (recommended)'
    Write-Host '   performance = Aggressive settings for high-end hardware'
    Write-Host ''
    Write-Host ' Hotkeys in-game: F1=Settings | F2/~/=Mouse-look | F3=HUD | F11=Fullscreen'
    Write-Host ''
    if ($isAdmin) {
        Write-Host ' Uninstall: Use Windows "Add or Remove Programs" or run Uninstall-VIctory-AMD.ps1'
    } else {
        Write-Host ' Uninstall: Run scripts\Uninstall-VIctory-AMD.ps1 (run as admin for full cleanup)'
    }
    Write-Host '========================================================================='
}

# Main execution
if ($Uninstall) {
    $uninstallScript = Join-Path $Root 'scripts\Uninstall-VIctory-AMD.ps1'
    if (Test-Path -LiteralPath $uninstallScript) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $uninstallScript -Force
    } else {
        Write-Host 'Uninstaller not found. Run installer first or delete folder manually.' -ForegroundColor Red
    }
    exit 0
}

if ($CheckOnly) {
    $ok = Test-Dependencies
    if ($ok) { exit 0 } else { exit 1 }
}

$depsOk = Test-Dependencies
if (-not $depsOk) {
    Write-Host 'Installation aborted due to missing dependencies.' -ForegroundColor Red
    exit 1
}

Create-Directories
Setup-Config
Create-Shortcuts
Register-Uninstaller

if ($AutoWarm) {
    Run-AutoWarm
}

Show-Summary