# Mascot and interactive menu.

function Show-Mascot([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $text = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8)
    $previous = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
        Write-Host $text -ForegroundColor Cyan
    }
    finally { [Console]::OutputEncoding = $previous }
}

function Start-Menu($Config, [string]$ConfigPath, [string]$MascotPath) {
    $actions = @{ '1' = 'resume'; '2' = 'connect'; '3' = 'go'; '4' = 'hibernate' }
    while ($true) {
        Clear-Host
        if ($Config.showMascot) { Show-Mascot $MascotPath }
        Write-Host '=== Dev Box ===' -ForegroundColor White
        $null = Show-Status $Config
        Write-Host ''
        Write-Host '  [1] Resume'
        Write-Host '  [2] Connect (RDP)'
        Write-Host '  [3] Resume + connect'
        Write-Host '  [4] Hibernate'
        Write-Host '  [S] Setup'
        Write-Host '  [R] Refresh'
        Write-Host '  [Q] Quit'
        Write-Host ''
        $answer = Read-Host 'Choose'
        if ($null -eq $answer) { return }  # input closed
        $choice = $answer.Trim().ToLower()
        if ($choice -eq 'q') { return }
        if ($choice -eq 'r') { continue }
        if ($choice -eq 's') {
            $new = Invoke-Setup $ConfigPath
            if ($new) { $Config = $new }
        }
        elseif ($actions.ContainsKey($choice)) { $null = Invoke-DevBoxAction $actions[$choice] $Config }
        else {
            Write-Host 'Unknown option.' -ForegroundColor Yellow
            Start-Sleep -Seconds 1
            continue
        }
        $null = Read-Host "`nDone. Press Enter"
    }
}
