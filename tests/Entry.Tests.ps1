$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)

# Runs a copy of the tool as a real process, with a stub az.cmd first on PATH and stdin closed.
Describe 'devbox.cmd' {
    $app = Join-Path $TestDrive 'my app'
    $bin = Join-Path $TestDrive 'bin'
    New-Item -ItemType Directory $app, $bin | Out-Null
    Copy-Item "$root\devbox.cmd", "$root\devbox.ps1", "$root\lib", "$root\assets" $app -Recurse
    $configFile = Join-Path $app 'config.json'
    # A runner script avoids nested quoting around the path with a space.
    Set-Content "$bin\run.cmd" "@call `"$app\devbox.cmd`" %* <nul 2>&1" -Encoding Ascii
    $good = '{"devBoxName":"box","devCenter":"dc","project":"proj"}'

    function Set-Stub([string[]]$Lines) { Set-Content "$bin\az.cmd" (@('@echo off') + $Lines) -Encoding Ascii }
    function Invoke-Tool([string]$Action) {
        $oldPath = $env:PATH
        $env:PATH = "$bin;$env:SystemRoot\System32;$env:SystemRoot\System32\WindowsPowerShell\v1.0"
        try { $script:out = (& "$bin\run.cmd" $Action | Out-String); $script:code = $LASTEXITCODE }
        finally { $env:PATH = $oldPath }
    }

    It 'prints status and exits 0' {
        Set-Content $configFile $good
        Set-Stub 'echo {"powerState":"Running"}'
        Invoke-Tool 'status'
        $script:out | Should Match 'box\s+Running'
        $script:code | Should Be 0
    }
    It 'shows the az error and exits 1' {
        Set-Stub 'echo ERROR: DevBoxNotFound 1>&2', 'exit /b 3'
        Invoke-Tool 'status'
        $script:out | Should Match 'DevBoxNotFound'
        $script:code | Should Be 1
    }
    It 'explains a missing extension' {
        Set-Stub "echo ERROR: 'devcenter' is misspelled or not recognized by the system. 1>&2", 'exit /b 2'
        Invoke-Tool 'status'
        $script:out | Should Match 'az extension add --name devcenter'
        $script:code | Should Be 1
    }
    It 'explains a missing Azure CLI' {
        Remove-Item "$bin\az.cmd"
        Invoke-Tool 'status'
        $script:out | Should Match 'winget install'
        $script:code | Should Be 1
    }
    It 'rejects an unknown action' {
        Invoke-Tool 'dance'
        $script:out | Should Match 'Usage'
        $script:code | Should Be 1
    }
    It 'points to setup when there is no config' {
        Remove-Item $configFile
        Set-Stub 'exit /b 0'
        Invoke-Tool 'go'
        $script:out | Should Match 'devbox.cmd setup'
        $script:code | Should Be 1
    }
    It 'menu quits on closed input' {
        Set-Content $configFile $good
        Set-Stub 'echo {"powerState":"Running"}'
        Invoke-Tool ''
        $script:out | Should Match 'Hibernate'
        $script:code | Should Be 0
    }
}
