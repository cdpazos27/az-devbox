# The only file that runs the Azure CLI.
# Avoid parentheses and shell metacharacters in arguments: az is a .cmd file and cmd interprets them.

# True in the menu and in setup. One-shot actions leave it false and must never prompt.
$script:Interactive = $false

# Without this, az itself can stop and ask to install a missing extension.
$env:AZURE_EXTENSION_USE_DYNAMIC_INSTALL = 'no'

$script:AzInstallHint = 'Install it with: winget install --exact --id Microsoft.AzureCLI  (or https://aka.ms/installazurecliwindows), then open a new window.'
$script:ExtensionHint = 'Run: az extension add --name devcenter'
$script:LoginHint     = 'Run: az login'

function Test-AzInstalled { [bool](Get-Command az -CommandType Application -ErrorAction SilentlyContinue) }

function Invoke-Az([string[]]$Arguments) {
    if (-not (Test-AzInstalled)) {
        return [pscustomobject]@{ Success = $false; Output = ''; ErrorText = "Azure CLI not found. $script:AzInstallHint" }
    }
    $ErrorActionPreference = 'Continue'  # 5.1 turns redirected stderr into error records
    $lines = @(& az @Arguments --only-show-errors 2>&1)
    $success = $LASTEXITCODE -eq 0
    $output = @($lines | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] })
    # A blank stderr line arrives as the bare exception type name.
    $errors = @($lines | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] } | ForEach-Object { "$_" } |
        Where-Object { $_ -ne 'System.Management.Automation.RemoteException' })
    [pscustomobject]@{ Success = $success; Output = $output -join "`n"; ErrorText = $errors -join "`n" }
}

# Runs a program attached to the console, so its own prompts work.
function Invoke-Console([string]$File, [string[]]$Arguments) {
    $path = (Get-Command $File -CommandType Application | Select-Object -First 1).Source
    $process = Start-Process -FilePath $path -ArgumentList $Arguments -NoNewWindow -PassThru
    $null = $process.Handle  # without this, ExitCode is empty in 5.1
    $process.WaitForExit()   # -Wait would also wait for a browser opened by az login
    $process.ExitCode -eq 0
}

function ConvertFrom-AzJson([string]$Text) {
    if (-not $Text.Trim()) { return }
    $value = ConvertFrom-Json $Text
    $value  # a separate statement, so arrays are enumerated
}

function Test-LoginError([string]$Text) { $Text -match "AADSTS|az login" }

function Write-AzError($Result) {
    Write-Host $Result.ErrorText -ForegroundColor Red
    if ($Result.ErrorText -match "'devcenter' is misspelled") { Write-Host $script:ExtensionHint -ForegroundColor Yellow }
    elseif (Test-LoginError $Result.ErrorText) { Write-Host $script:LoginHint -ForegroundColor Yellow }
}

# Enter means yes. Closed input gives null, which must mean no, or callers would loop forever.
function Read-YesNo([string]$Question) {
    $answer = Read-Host "$Question (Y/n)"
    ($null -ne $answer) -and ($answer -notmatch '^\s*[Nn]')
}

# A coworker can have Dev Box access without any visible subscription.
function Invoke-AzLogin { Invoke-Console 'az' @('login', '--allow-no-subscriptions') }

function Invoke-AzWithLogin([string[]]$Arguments) {
    $result = Invoke-Az $Arguments
    if ($result.Success -or -not $script:Interactive -or -not (Test-LoginError $result.ErrorText)) { return $result }
    Write-Host 'Azure login is missing or has expired.' -ForegroundColor Yellow
    if (-not (Read-YesNo "Run 'az login' now?")) { return $result }
    if (-not (Invoke-AzLogin)) { return $result }
    Invoke-Az $Arguments
}
