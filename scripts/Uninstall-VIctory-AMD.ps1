param(
    [switch]\False
)

\Stop = 'Continue'
\C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo = 'C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo'.Replace('\', '\\')

Write-Host 'Uninstalling VIctory-NVIDIA-AMD Portable...'

# Remove shortcuts
\ = @(
    [Environment]::GetFolderPath('Desktop'),
    [Environment]::GetFolderPath('CommonDesktopDirectory'),
    Join-Path ([Environment]::GetFolderPath('StartMenu')) 'Programs\VIctory-NVIDIA-AMD',
    Join-Path ([Environment]::GetFolderPath('CommonStartMenu')) 'Programs\VIctory-NVIDIA-AMD'
)

foreach (\ in \) {
    if (Test-Path -LiteralPath \) {
        Get-ChildItem -LiteralPath \ -Filter '*VIctory*' -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
    }
}

# Remove generated files (keep source)
\ = @(
    Join-Path \C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo 'victory-config.json',
    Join-Path \C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo 'game-path.txt',
    Join-Path \C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo 'cache',
    Join-Path \C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo 'data',
    Join-Path \C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo 'logs',
    Join-Path \C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo 'tmp',
    Join-Path \C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo 'pipelines'
)

foreach (\ in \) {
    if (Test-Path -LiteralPath \) {
        Remove-Item -LiteralPath \ -Recurse -Force -ErrorAction SilentlyContinue
        Write-Host "Removed: \"
    }
}

Write-Host 'Uninstall complete. Source files in' \C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo 'were preserved.'
Write-Host 'To fully remove, delete the folder:' \C:\Users\Xypic\OneDrive\Documents\VIctory-NVIDIA-AMD-Portable\VIctory-Turbo
