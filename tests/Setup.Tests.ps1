$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
foreach ($f in 'Az', 'Config', 'DevBox', 'Setup') { . "$root\lib\$f.ps1" }

function New-Result($Success, $Output = '', $ErrorText = '') {
    [pscustomobject]@{ Success = $Success; Output = $Output; ErrorText = $ErrorText }
}

Describe 'Resolve-Prerequisite' {
    Mock Write-Host { }
    It 'fixes, checks again and passes' {
        $script:ready = $false
        Mock Read-YesNo { $true }
        Resolve-Prerequisite 'X' { $script:ready } 'Fix?' { $script:ready = $true } 'manual' | Should Be $true
    }
    It 'stops when declined' {
        Mock Read-YesNo { $false }
        Resolve-Prerequisite 'X' { $false } 'Fix?' { throw 'ran fix' } 'manual' | Should Be $false
    }
}

Describe 'Find-DevBoxes' {
    Mock Write-Host { }
    $script:boxSub = 'sub-1'
    Mock Invoke-Az {
        $line = $Arguments -join ' '
        if ($line -like 'account list*') {
            return New-Result $true '[{"id":"sub-2","state":"Enabled","isDefault":false,"tenantId":"t"},{"id":"sub-1","state":"Enabled","isDefault":true,"tenantId":"t"},{"id":"t","state":"Enabled","isDefault":false,"tenantId":"t"}]'
        }
        if ($line -like 'resource list*') {
            if ($line -like "*$script:boxSub*") { return New-Result $true '[{"id":"/p/1"}]' }
            return New-Result $true '[]'
        }
        if ($line -like 'resource show*') { return New-Result $true '{"properties":{"devCenterId":"/x/devcenters/dc-1"}}' }
        if ($line -like 'devcenter dev dev-box list*') { return New-Result $true '[{"name":"box","projectName":"proj"}]' }
        throw "unexpected: $line"
    }
    It 'stops at the default subscription when it has boxes' {
        $boxes = @(Find-DevBoxes)
        $boxes.Count | Should Be 1
        $boxes[0].devBoxName | Should Be 'box'
        $boxes[0].project | Should Be 'proj'
        $boxes[0].devCenter | Should Be 'dc-1'
        Assert-MockCalled Invoke-Az -Times 1 -Exactly -Scope It -ParameterFilter { $Arguments[0] -eq 'resource' -and $Arguments[1] -eq 'list' }
    }
    It 'looks further when the default has none, skipping tenant-only entries' {
        $script:boxSub = 'sub-2'
        @(Find-DevBoxes).Count | Should Be 1
        Assert-MockCalled Invoke-Az -Times 2 -Exactly -Scope It -ParameterFilter { $Arguments[0] -eq 'resource' -and $Arguments[1] -eq 'list' }
    }
    It 'returns nothing when discovery fails' {
        Mock Invoke-Az { New-Result $false '' 'denied' }
        @(Find-DevBoxes).Count | Should Be 0
    }
}

Describe 'Invoke-Setup' {
    Mock Write-Host { }
    Mock Confirm-Prerequisites { $true }
    Mock Find-DevBoxes { [pscustomobject]@{ devBoxName = 'one'; project = 'p'; devCenter = 'dc' }, [pscustomobject]@{ devBoxName = 'two'; project = 'p'; devCenter = 'dc' } }
    function Set-Answers { $script:answers = New-Object Collections.Queue; $args | ForEach-Object { $script:answers.Enqueue($_) } }
    Mock Read-Host { if ($script:answers.Count) { $script:answers.Dequeue() } else { $null } }
    BeforeEach { $path = Join-Path $TestDrive ([guid]::NewGuid().ToString() + '.json') }

    It 'saves the picked box' {
        Set-Answers '2'
        (Invoke-Setup $path).devBoxName | Should Be 'two'
        (Read-DevBoxConfig $path).Config.devBoxName | Should Be 'two'
    }
    It 'asks again after a bad pick, and Enter takes the first' {
        Set-Answers '9' ''
        (Invoke-Setup $path).devBoxName | Should Be 'one'
    }
    It 'verifies and saves typed values' {
        Mock Get-DevBox { [pscustomobject]@{ powerState = 'Running' } }
        Set-Answers 'm' 'dc9' 'p9' 'b9'
        $c = Invoke-Setup $path
        "$($c.devCenter)/$($c.project)/$($c.devBoxName)" | Should Be 'dc9/p9/b9'
    }
    It 'can save anyway when verification fails' {
        Mock Get-DevBox { $null }
        Set-Answers 'm' 'dc9' 'p9' 'b9' 's'
        (Invoke-Setup $path).devBoxName | Should Be 'b9'
    }
    It 'can retry when verification fails' {
        Mock Get-DevBox { if ($Config.devBoxName -eq 'good') { [pscustomobject]@{ powerState = 'Running' } } }
        Set-Answers 'm' 'dc9' 'p9' 'bad' 'r' 'dc9' 'p9' 'good'
        (Invoke-Setup $path).devBoxName | Should Be 'good'
    }
    It 'cancels on closed input without writing a file' {
        Set-Answers
        Invoke-Setup $path | Should BeNullOrEmpty
        Test-Path $path | Should Be $false
    }
    It 'keeps optional settings on a rerun' {
        [IO.File]::WriteAllText($path, '{"devBoxName":"old","devCenter":"dc","project":"p","pollSeconds":5,"showMascot":false}')
        Set-Answers '1'
        $c = Invoke-Setup $path
        $c.devBoxName | Should Be 'one'
        $c.pollSeconds | Should Be 5
        $c.showMascot | Should Be $false
    }
    It 'does not replace invalid JSON without asking' {
        [IO.File]::WriteAllText($path, '{oops')
        Set-Answers 'n'
        Invoke-Setup $path | Should BeNullOrEmpty
        [IO.File]::ReadAllText($path) | Should Be '{oops'
    }
}
