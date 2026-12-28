# Status, resume, connect and hibernate for the configured dev box.

$script:MaxFailedReads = 3

function Get-DevBoxArguments([string[]]$Verb, $Config) {
    @('devcenter', 'dev', 'dev-box') + $Verb + @(
        '--name', $Config.devBoxName, '--dev-center-name', $Config.devCenter,
        '--project-name', $Config.project, '--user-id', $Config.userId, '-o', 'json')
}

# Returns the dev box, or nothing after printing the error.
function Get-DevBox($Config) {
    $result = Invoke-AzWithLogin (Get-DevBoxArguments 'show' $Config)
    if ($result.Success) { ConvertFrom-AzJson $result.Output } else { Write-AzError $result }
}

function Get-ElapsedSeconds($Stopwatch) { [int]$Stopwatch.Elapsed.TotalSeconds }

function Open-RdpUrl([string]$Url) { Start-Process $Url }

function Wait-PowerState([string]$Target, $Config) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $failed = 0
    while ($true) {
        $result = Invoke-Az (Get-DevBoxArguments 'show' $Config)
        $elapsed = Get-ElapsedSeconds $watch
        if ($result.Success) {
            $failed = 0
            $state = (ConvertFrom-AzJson $result.Output).powerState
            Write-Host "  [$elapsed s] $state"
            if ($state -eq $Target) { return $true }
        }
        else {
            $failed++
            Write-Host "  [$elapsed s] Status read failed ($failed of $script:MaxFailedReads)" -ForegroundColor Yellow
            if ($failed -ge $script:MaxFailedReads) { Write-AzError $result; return $false }
        }
        if ($elapsed -ge $Config.pollTimeoutSeconds) {
            Write-Host "Timed out waiting for '$Target'." -ForegroundColor Red
            return $false
        }
        Start-Sleep -Seconds $Config.pollSeconds
    }
}

function Show-Status($Config, [string]$Label = $Config.devBoxName) {
    $box = Get-DevBox $Config
    if (-not $box) { return $false }
    $color = switch ($box.powerState) { 'Running' { 'Green' } 'Hibernated' { 'Cyan' } default { 'Yellow' } }
    Write-Host "$Label  " -NoNewline
    Write-Host $box.powerState -ForegroundColor $color
    $true
}

function Invoke-Resume($Config) {
    $box = Get-DevBox $Config
    if (-not $box) { return $false }
    if ($box.powerState -eq 'Running') { Write-Host 'Already running.'; return $true }
    Write-Host "Resuming $($Config.devBoxName) (was $($box.powerState))..."
    $result = Invoke-AzWithLogin (Get-DevBoxArguments @('start', '--no-wait') $Config)
    if (-not $result.Success) { Write-AzError $result; return $false }
    Wait-PowerState 'Running' $Config
}

function Invoke-Connect($Config) {
    $box = Get-DevBox $Config
    if (-not $box) { return $false }
    if ($box.powerState -ne 'Running') {
        Write-Host "Dev box is '$($box.powerState)', not Running. Resume it first." -ForegroundColor Yellow
        return $false
    }
    $result = Invoke-AzWithLogin (Get-DevBoxArguments 'show-remote-connection' $Config)
    if (-not $result.Success) { Write-AzError $result; return $false }
    $url = (ConvertFrom-AzJson $result.Output).rdpConnectionUrl
    if (-not $url) { Write-Host 'Azure returned no RDP connection.' -ForegroundColor Red; return $false }
    Write-Host 'Launching RDP session...'
    Open-RdpUrl $url
    $true
}

function Invoke-Hibernate($Config) {
    $box = Get-DevBox $Config
    if (-not $box) { return $false }
    if ($box.powerState -eq 'Hibernated') { Write-Host 'Already hibernated.'; return $true }
    if ($box.powerState -ne 'Running') {
        Write-Host "Dev box is '$($box.powerState)', not Running. Nothing to hibernate." -ForegroundColor Yellow
        return $false
    }
    # A one-shot hibernate was an explicit request, so only the menu asks.
    if ($script:Interactive) {
        $answer = Read-Host "Hibernate $($Config.devBoxName)? Open work is kept in memory, but active sessions disconnect. (y/N)"
        if ($answer -notmatch '^\s*[Yy]') { Write-Host 'Cancelled.'; return $true }
    }
    Write-Host "Hibernating $($Config.devBoxName)..."
    $result = Invoke-AzWithLogin (Get-DevBoxArguments @('stop', '--hibernate', 'true', '--no-wait') $Config)
    if (-not $result.Success) { Write-AzError $result; return $false }
    Wait-PowerState 'Hibernated' $Config
}

function Invoke-DevBoxAction([string]$Name, $Config) {
    switch ($Name) {
        'status'    { Show-Status $Config }
        'resume'    { Invoke-Resume $Config }
        'connect'   { Invoke-Connect $Config }
        'hibernate' { Invoke-Hibernate $Config }
        'go'        { if (Invoke-Resume $Config) { Invoke-Connect $Config } else { $false } }
    }
}
