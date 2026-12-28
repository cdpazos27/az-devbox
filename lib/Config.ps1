# Reads and writes config.json.

function New-ConfigResult([string]$Status, $Config, [string]$Message) {
    [pscustomobject]@{ Status = $Status; Config = $Config; Message = $Message }
}

# Values end up on a cmd command line, so only allow characters cmd leaves alone.
function Test-SafeName([string]$Value) { $Value -match '^[A-Za-z0-9][A-Za-z0-9 _.\-]*$' }

# Status: Ok, Missing, Incomplete (required value absent) or Invalid (bad JSON or bad value).
function Read-DevBoxConfig([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return New-ConfigResult 'Missing' $null "No config file at $Path" }
    $raw = $null
    try { $raw = ConvertFrom-Json ([IO.File]::ReadAllText($Path)) } catch { }
    if ($raw -isnot [System.Management.Automation.PSCustomObject]) {
        return New-ConfigResult 'Invalid' $null "Not valid JSON: $Path"
    }

    $config = [pscustomobject][ordered]@{
        devBoxName = $raw.devBoxName; devCenter = $raw.devCenter; project = $raw.project
        userId = 'me'; pollSeconds = 10; pollTimeoutSeconds = 300; showMascot = $true
    }
    foreach ($key in 'userId', 'pollSeconds', 'pollTimeoutSeconds', 'showMascot') {
        if ($null -ne $raw.$key) { $config.$key = $raw.$key }
    }

    foreach ($key in 'pollSeconds', 'pollTimeoutSeconds') {
        $number = $config.$key -as [int]
        if (-not $number -or $number -lt 1) { return New-ConfigResult 'Invalid' $null "'$key' must be a whole number above 0 in $Path" }
        $config.$key = $number
    }
    if ($config.showMascot -isnot [bool]) { return New-ConfigResult 'Invalid' $null "'showMascot' must be true or false in $Path" }

    $missing = @()
    foreach ($key in 'devBoxName', 'devCenter', 'project', 'userId') {
        if (-not $config.$key) { $missing += $key }
        elseif (-not (Test-SafeName $config.$key)) { return New-ConfigResult 'Invalid' $null "'$key' contains unsupported characters in $Path" }
    }
    if ($missing) { return New-ConfigResult 'Incomplete' $config "Missing $($missing -join ', ') in $Path" }
    New-ConfigResult 'Ok' $config ''
}

function Save-DevBoxConfig([string]$Path, $Config) {
    [IO.File]::WriteAllText($Path, ($Config | ConvertTo-Json) + "`r`n")
}
