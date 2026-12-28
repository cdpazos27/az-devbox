# Prerequisite checks and first-run setup.

# Checks, offers the fix, and checks again until it passes or the user declines.
function Resolve-Prerequisite([string]$Name, [scriptblock]$Check, [string]$Question, [scriptblock]$Fix, [string]$Manual) {
    while (-not (& $Check)) {
        Write-Host "  [!!] $Name" -ForegroundColor Yellow
        if (-not (Read-YesNo "       $Question")) {
            Write-Host "       $Manual" -ForegroundColor Yellow
            return $false
        }
        $null = & $Fix
    }
    Write-Host "  [ok] $Name" -ForegroundColor Green
    $true
}

# A fresh install changes PATH in the registry, not in this process.
function Update-SessionPath {
    $all = @([Environment]::GetEnvironmentVariable('Path', 'Machine'), [Environment]::GetEnvironmentVariable('Path', 'User'), $env:PATH)
    $env:PATH = ($all -join ';').Split(';').Where({ $_ }) -join ';'
}

function Install-AzureCli {
    if (Get-Command winget -CommandType Application -ErrorAction SilentlyContinue) {
        $null = Invoke-Console 'winget' @('install', '--exact', '--id', 'Microsoft.AzureCLI')
    }
    else {
        $null = Read-Host '       winget is not available. Install from https://aka.ms/installazurecliwindows, then press Enter'
    }
    Update-SessionPath
}

function Confirm-Prerequisites {
    Write-Host 'Checking requirements...'
    (Resolve-Prerequisite 'Azure CLI' { Test-AzInstalled } 'Not installed. Install it now?' { Install-AzureCli } $script:AzInstallHint) -and
    (Resolve-Prerequisite 'devcenter extension' { (Invoke-Az @('extension', 'show', '--name', 'devcenter')).Success } `
        'Not installed. Install it now?' { Invoke-Console 'az' @('extension', 'add', '--name', 'devcenter') } $script:ExtensionHint) -and
    (Resolve-Prerequisite 'Azure login' { (Invoke-Az @('account', 'show')).Success } `
        "Not logged in. Run 'az login' now?" { Invoke-AzLogin } $script:LoginHint)
}

function Get-DevCenterNames([string]$Subscription) {
    $list = Invoke-Az @('resource', 'list', '--resource-type', 'Microsoft.DevCenter/projects', '--subscription', $Subscription, '-o', 'json')
    if (-not $list.Success) { return }
    $names = foreach ($project in ConvertFrom-AzJson $list.Output) {
        $show = Invoke-Az @('resource', 'show', '--ids', $project.id, '-o', 'json')
        if ($show.Success) {
            $id = (ConvertFrom-AzJson $show.Output).properties.devCenterId
            if ($id) { $id.Split('/')[-1] }
        }
    }
    $names | Select-Object -Unique
}

# Looks in the default subscription first, and in the others only when that finds nothing.
function Find-DevBoxes {
    $accounts = Invoke-AzWithLogin @('account', 'list', '-o', 'json')
    if (-not $accounts.Success) { return }
    # An entry whose id equals its tenant is a login without a subscription.
    $subscriptions = ConvertFrom-AzJson $accounts.Output |
        Where-Object { $_.state -eq 'Enabled' -and $_.id -ne $_.tenantId } |
        Sort-Object { -not $_.isDefault }
    foreach ($subscription in $subscriptions) {
        $boxes = @(foreach ($center in Get-DevCenterNames $subscription.id) {
            $list = Invoke-AzWithLogin @('devcenter', 'dev', 'dev-box', 'list', '--dev-center-name', $center, '--user-id', 'me', '-o', 'json')
            if ($list.Success) {
                foreach ($box in ConvertFrom-AzJson $list.Output) {
                    [pscustomobject]@{ devBoxName = $box.name; project = $box.projectName; devCenter = $center }
                }
            }
        })
        if ($boxes) { return $boxes }
    }
}

# Returns a trimmed name, or nothing when the user cancels with a blank answer.
function Read-Name([string]$Label) {
    while ($true) {
        $value = "$(Read-Host "  $Label")".Trim()
        if (-not $value) { return }
        if (Test-SafeName $value) { return $value }
        Write-Host '  Use only letters, digits, spaces, dots, dashes and underscores.' -ForegroundColor Yellow
    }
}

function Set-ConfigNames($Config, [string]$DevCenter, [string]$Project, [string]$DevBoxName) {
    $Config.devCenter = $DevCenter; $Config.project = $Project; $Config.devBoxName = $DevBoxName
}

# Fills $Config from typed values. Returns false when cancelled.
function Read-ManualConfig($Config) {
    while ($true) {
        Write-Host 'Enter your dev box details (find them at https://devbox.microsoft.com). Leave blank to cancel.'
        $center = Read-Name 'Dev center'
        if (-not $center) { return $false }
        $project = Read-Name 'Project'
        if (-not $project) { return $false }
        $name = Read-Name 'Dev box name'
        if (-not $name) { return $false }
        Set-ConfigNames $Config $center $project $name

        Write-Host 'Checking...'
        if (Get-DevBox $Config) { return $true }
        $answer = Read-Host 'Could not reach that dev box. [R] Retry, [S] Save anyway, [Q] Cancel'
        if ($answer -match '^\s*[Ss]') { return $true }
        if ($answer -notmatch '^\s*[Rr]') { return $false }
    }
}

# Fills $Config from a pick or typed values. Returns false when cancelled.
function Select-DevBox($Config) {
    Write-Host 'Looking for your dev boxes...'
    $boxes = @(Find-DevBoxes)
    if (-not $boxes) {
        Write-Host 'None found automatically.' -ForegroundColor Yellow
        return Read-ManualConfig $Config
    }
    for ($i = 0; $i -lt $boxes.Count; $i++) {
        Write-Host "  [$($i + 1)] $($boxes[$i].devBoxName)   ($($boxes[$i].project) / $($boxes[$i].devCenter))"
    }
    while ($true) {
        $answer = Read-Host 'Use which? Enter for 1, M to type it, Q to cancel'
        if ($null -eq $answer -or $answer -match '^\s*[Qq]') { return $false }
        if ($answer -match '^\s*[Mm]') { return Read-ManualConfig $Config }
        if (-not $answer.Trim()) { $answer = '1' }
        $number = $answer -as [int]
        if ($number -ge 1 -and $number -le $boxes.Count) {
            $box = $boxes[$number - 1]
            Set-ConfigNames $Config $box.devCenter $box.project $box.devBoxName
            return $true
        }
        Write-Host 'Not in the list.' -ForegroundColor Yellow
    }
}

# Returns the saved config, or nothing when cancelled.
function Invoke-Setup([string]$ConfigPath) {
    Write-Host '=== Setup ===' -ForegroundColor White
    $current = Read-DevBoxConfig $ConfigPath
    if ($current.Status -eq 'Invalid') {
        Write-Host $current.Message -ForegroundColor Yellow
        if (-not (Read-YesNo 'Replace this file with a new one?')) { return }
    }
    if (-not (Confirm-Prerequisites)) { return }

    # Keep optional settings from an existing file.
    $config = $current.Config
    if (-not $config) {
        $config = [pscustomobject][ordered]@{
            devBoxName = ''; devCenter = ''; project = ''
            userId = 'me'; pollSeconds = 10; pollTimeoutSeconds = 300; showMascot = $true
        }
    }
    if (-not (Select-DevBox $config)) { Write-Host 'Setup cancelled.'; return }
    Save-DevBoxConfig $ConfigPath $config
    Write-Host "Saved to $ConfigPath" -ForegroundColor Green
    $config
}
