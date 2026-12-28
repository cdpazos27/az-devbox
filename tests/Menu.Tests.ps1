$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
foreach ($f in 'Az', 'Config', 'DevBox', 'Setup', 'Menu') { . "$root\lib\$f.ps1" }

Describe 'Get-ArtLines' {
    It 'pads every line to the same width' {
        foreach ($name in 'mascot', 'title') {
            $lines = @(Get-ArtLines "$root\assets\$name.txt")
            $lines.Count | Should BeGreaterThan 3
            @($lines | ForEach-Object { $_.Length } | Select-Object -Unique).Count | Should Be 1
        }
    }
    It 'returns nothing for a missing file' { @(Get-ArtLines "$root\assets\none.txt").Count | Should Be 0 }
}

Describe 'Show-MenuScreen' {
    $config = [pscustomobject]@{ devBoxName = 'box'; devCenter = 'dc'; project = 'proj'; showMascot = $true }
    Mock Write-Host { $script:screen += "$Object"; if (-not $NoNewline) { $script:screen += "`n" } }
    function Get-Screen { $script:screen = ''; Show-MenuScreen $config "$root\assets"; $script:screen.Split("`n") }
    $art = @(Get-ArtLines "$root\assets\mascot.txt")

    It 'puts the options to the right of the cat, aligned' {
        Mock Get-WindowWidth { 120 }
        $lines = Get-Screen
        $rows = @($lines | Where-Object { $_ -match '\[[1-4]\]' })
        $rows.Count | Should Be 4
        @($rows | ForEach-Object { $_.IndexOf('[') } | Select-Object -Unique).Count | Should Be 1
        $rows[0].IndexOf('[') | Should BeGreaterThan $art[0].Length
        ($lines -join "`n").Contains($art[4]) | Should Be $true
    }
    It 'fits the default 80 column window' {
        Mock Get-WindowWidth { 80 }
        $lines = Get-Screen
        ($lines -join "`n").Contains($art[4]) | Should Be $true
        ($lines | Measure-Object Length -Maximum).Maximum | Should BeLessThan 80
    }
    It 'drops the art but keeps the options when narrow or switched off' {
        Mock Get-WindowWidth { 50 }
        $text = (Get-Screen) -join "`n"
        $text.Contains($art[4]) | Should Be $false
        $text | Should Match '\[4\] Hibernate'
        ($text -split "`n" | Measure-Object Length -Maximum).Maximum | Should BeLessThan 50

        Mock Get-WindowWidth { 120 }
        $config.showMascot = $false
        $text = (Get-Screen) -join "`n"
        $text | Should Match 'DEV BOX'
        $text | Should Match '\[Q\] Quit'
        $text -match '[\u2800-\u28FF]' | Should Be $false
    }
}
