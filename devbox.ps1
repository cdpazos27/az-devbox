# Control a Microsoft Dev Box: resume, connect (RDP), hibernate.
# Without an action it opens the menu. See README.md.

param([string]$Action)

foreach ($name in 'Az', 'Config', 'DevBox', 'Setup', 'Menu') { . "$PSScriptRoot\lib\$name.ps1" }

$configPath = Join-Path $PSScriptRoot 'config.json'
$oneShot = 'status', 'resume', 'connect', 'hibernate', 'go'

if ($Action -eq 'setup') {
    $script:Interactive = $true
    if (Invoke-Setup $configPath) { exit 0 } else { exit 1 }
}

if ($Action -and $Action -notin $oneShot) {
    Write-Host "Unknown action '$Action'." -ForegroundColor Red
    Write-Host "Usage: devbox.cmd [$(($oneShot + 'setup') -join ' | ')]"
    exit 1
}

if ($Action) {
    $current = Read-DevBoxConfig $configPath
    if ($current.Status -ne 'Ok') {
        Write-Host $current.Message -ForegroundColor Red
        Write-Host 'Run: devbox.cmd setup' -ForegroundColor Yellow
        exit 1
    }
    if (Invoke-DevBoxAction $Action $current.Config) { exit 0 } else { exit 1 }
}

$script:Interactive = $true
$current = Read-DevBoxConfig $configPath
$config = $null
if ($current.Status -eq 'Ok') {
    if (Confirm-Prerequisites) { $config = $current.Config }
}
else {
    $config = Invoke-Setup $configPath
}
if (-not $config) {
    # Keep a double-clicked window open so the message can be read.
    $null = Read-Host "`nPress Enter to close"
    exit 1
}
Start-Menu $config $configPath (Join-Path $PSScriptRoot 'assets\mascot.txt')
exit 0
