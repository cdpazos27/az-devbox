# Title, mascot and interactive menu.

# Returns the lines of an art file, padded to one width so text can sit beside them.
function Get-ArtLines([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $lines = [IO.File]::ReadAllText($Path, [Text.Encoding]::UTF8).TrimEnd("`r", "`n") -split "`r?`n"
    $width = ($lines | Measure-Object Length -Maximum).Maximum
    $lines | ForEach-Object { $_.PadRight($width) }
}

# Zero or less means unknown, for example when output is redirected.
function Get-WindowWidth { try { [Console]::WindowWidth } catch { 0 } }

function Show-MenuScreen($Config, [string]$AssetPath) {
    # One entry per row beside the cat; blanks centre the text against its nine lines.
    $rows = @(
        @{ Text = '' }
        @{ Text = $Config.devBoxName; Color = 'White' }
        @{ Text = "$($Config.project) / $($Config.devCenter)"; Color = 'DarkGray' }
        @{ Text = '' }
        @{ Text = '[1] Resume              [S] Setup' }
        @{ Text = '[2] Connect (RDP)       [R] Refresh' }
        @{ Text = '[3] Resume + connect    [Q] Quit' }
        @{ Text = '[4] Hibernate' }
    )
    $title = @(); $cat = @()
    if ($Config.showMascot) {
        $title = @(Get-ArtLines (Join-Path $AssetPath 'title.txt'))
        $cat = @(Get-ArtLines (Join-Path $AssetPath 'mascot.txt'))
    }
    $gap = 4
    $textWidth = ($rows | ForEach-Object { $_.Text.Length } | Measure-Object -Maximum).Maximum
    $window = Get-WindowWidth
    if ($cat -and $window -gt 0 -and $window -le 2 + $cat[0].Length + $gap + $textWidth) { $cat = @() }
    if ($title -and $window -gt 0 -and $window -le 2 + $title[0].Length) { $title = @() }

    $previous = [Console]::OutputEncoding
    try {
        [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false
        if ($title) { foreach ($line in $title) { Write-Host "  $line" -ForegroundColor Cyan } }
        else { Write-Host '  === DEV BOX ===' -ForegroundColor Cyan }
        Write-Host ''
        for ($i = 0; $i -lt [Math]::Max($cat.Count, $rows.Count); $i++) {
            $row = if ($i -lt $rows.Count) { $rows[$i] } else { @{ Text = '' } }
            $color = if ($row.Color) { $row.Color } else { 'Gray' }
            if ($cat) {
                $left = if ($i -lt $cat.Count) { $cat[$i] } else { ' ' * $cat[0].Length }
                Write-Host ("  $left" + ' ' * $gap) -NoNewline -ForegroundColor DarkCyan
            }
            else { Write-Host '  ' -NoNewline }
            Write-Host $row.Text -ForegroundColor $color
        }
        Write-Host ''
    }
    finally { [Console]::OutputEncoding = $previous }
}

function Start-Menu($Config, [string]$ConfigPath, [string]$AssetPath) {
    $actions = @{ '1' = 'resume'; '2' = 'connect'; '3' = 'go'; '4' = 'hibernate' }
    while ($true) {
        Clear-Host
        Show-MenuScreen $Config $AssetPath
        $null = Show-Status $Config '  Status:'
        Write-Host ''
        $answer = Read-Host '  Choose'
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
