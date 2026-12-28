$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
. "$root\lib\Az.ps1"

function New-Result($Success, $Output = '', $ErrorText = '') {
    [pscustomobject]@{ Success = $Success; Output = $Output; ErrorText = $ErrorText }
}

Describe 'Test-LoginError' {
    It 'recognises login problems' {
        Test-LoginError "ERROR: Please run 'az login' to setup account." | Should Be $true
        Test-LoginError 'AADSTS700082: The refresh token has expired' | Should Be $true
    }
    It 'ignores other errors' {
        Test-LoginError 'ERROR: (DevBoxNotFound) The dev box resource was not found.' | Should Be $false
        Test-LoginError '' | Should Be $false
    }
}

Describe 'ConvertFrom-AzJson' {
    It 'handles empty, single and multiple items' {
        @(ConvertFrom-AzJson '[]').Count | Should Be 0
        @(ConvertFrom-AzJson '').Count | Should Be 0
        @(ConvertFrom-AzJson '[{"a":1}]').Count | Should Be 1
        @(ConvertFrom-AzJson '[{"a":1},{"a":2}]').Count | Should Be 2
    }
}

Describe 'Read-YesNo' {
    It 'takes Enter as yes' { Mock Read-Host { '' }; Read-YesNo 'q' | Should Be $true }
    It 'takes n as no' { Mock Read-Host { 'n' }; Read-YesNo 'q' | Should Be $false }
    It 'takes closed input as no' { Mock Read-Host { $null }; Read-YesNo 'q' | Should Be $false }
}

Describe 'Invoke-AzWithLogin' {
    Mock Write-Host { }
    It 'logs in and retries once when interactive' {
        $script:Interactive = $true
        $script:calls = 0
        Mock Invoke-Az { $script:calls++; if ($script:calls -eq 1) { New-Result $false '' "run 'az login'" } else { New-Result $true 'ok' } }
        Mock Read-YesNo { $true }
        Mock Invoke-AzLogin { $true }
        (Invoke-AzWithLogin @('x')).Output | Should Be 'ok'
        $script:calls | Should Be 2
    }
    It 'does not prompt in a one-shot run' {
        $script:Interactive = $false
        Mock Invoke-Az { New-Result $false '' 'AADSTS50078' }
        Mock Read-YesNo { throw 'prompted' }
        (Invoke-AzWithLogin @('x')).Success | Should Be $false
    }
    It 'does not offer login for other errors' {
        $script:Interactive = $true
        Mock Invoke-Az { New-Result $false '' 'DevBoxNotFound' }
        Mock Read-YesNo { throw 'prompted' }
        (Invoke-AzWithLogin @('x')).Success | Should Be $false
    }
}
