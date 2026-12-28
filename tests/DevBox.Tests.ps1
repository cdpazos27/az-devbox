$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
foreach ($f in 'Az', 'Config', 'DevBox') { . "$root\lib\$f.ps1" }

$config = [pscustomobject]@{ devBoxName = 'box'; devCenter = 'dc'; project = 'proj'; userId = 'me'; pollSeconds = 10; pollTimeoutSeconds = 300 }

# States are consumed one per status read; the last one repeats. 'fail' is a failed read.
function Set-States { $script:states = [Collections.ArrayList]@($args); $script:verbs = @() }

Describe 'Invoke-DevBoxAction' {
    $script:Interactive = $false
    Mock Write-Host { }
    Mock Start-Sleep { }
    Mock Open-RdpUrl { }
    Mock Get-ElapsedSeconds { 0 }
    Mock Invoke-Az {
        $verb = $Arguments[3]
        $script:verbs += $verb
        $out = ''
        if ($verb -eq 'show') {
            $state = $script:states[0]
            if ($script:states.Count -gt 1) { $script:states.RemoveAt(0) }
            if ($state -eq 'fail') { return [pscustomobject]@{ Success = $false; Output = ''; ErrorText = 'boom' } }
            $out = '{"powerState":"' + $state + '"}'
        }
        if ($verb -eq 'show-remote-connection') { $out = '{"rdpConnectionUrl":"ms-avd:x"}' }
        [pscustomobject]@{ Success = $true; Output = $out; ErrorText = '' }
    }

    It 'status succeeds or fails with the read' {
        Set-States 'Running'; Invoke-DevBoxAction 'status' $config | Should Be $true
        Set-States 'fail'; Invoke-DevBoxAction 'status' $config | Should Be $false
    }
    It 'resume does nothing when running' {
        Set-States 'Running'; Invoke-DevBoxAction 'resume' $config | Should Be $true
        ($script:verbs -contains 'start') | Should Be $false
    }
    It 'resume starts and waits' {
        Set-States 'Hibernated' 'Hibernated' 'Running'
        Invoke-DevBoxAction 'resume' $config | Should Be $true
        ($script:verbs -contains 'start') | Should Be $true
    }
    It 'polling survives two failed reads in a row, and a good read resets the count' {
        Set-States 'Hibernated' 'fail' 'fail' 'Hibernated' 'fail' 'fail' 'Running'
        Invoke-DevBoxAction 'resume' $config | Should Be $true
    }
    It 'polling stops on the third failed read' {
        Set-States 'Hibernated' 'fail' 'fail' 'fail' 'Running'
        Invoke-DevBoxAction 'resume' $config | Should Be $false
    }
    It 'polling times out on elapsed time' {
        Mock Get-ElapsedSeconds { 301 }
        Set-States 'Hibernated'
        Invoke-DevBoxAction 'resume' $config | Should Be $false
    }
    It 'connect needs a running box' {
        Set-States 'Hibernated'; Invoke-DevBoxAction 'connect' $config | Should Be $false
        Assert-MockCalled Open-RdpUrl -Times 0 -Exactly -Scope It
    }
    It 'go resumes then connects' {
        Set-States 'Hibernated' 'Running'; Invoke-DevBoxAction 'go' $config | Should Be $true
        Assert-MockCalled Open-RdpUrl -Times 1 -Exactly -Scope It -ParameterFilter { $Url -eq 'ms-avd:x' }
    }
    It 'one-shot hibernate does not ask' {
        Mock Read-Host { throw 'prompted' }
        Set-States 'Running' 'Hibernated'; Invoke-DevBoxAction 'hibernate' $config | Should Be $true
        ($script:verbs -contains 'stop') | Should Be $true
    }
    It 'menu hibernate asks, and Enter cancels' {
        $script:Interactive = $true
        Mock Read-Host { '' }
        Set-States 'Running'; Invoke-DevBoxAction 'hibernate' $config | Should Be $true
        ($script:verbs -contains 'stop') | Should Be $false
        $script:Interactive = $false
    }
}
