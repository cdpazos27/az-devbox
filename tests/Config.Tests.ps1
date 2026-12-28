$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
. "$root\lib\Config.ps1"

Describe 'Read-DevBoxConfig' {
    $path = Join-Path $TestDrive 'config.json'
    function Read-Text($Text) { [IO.File]::WriteAllText($path, $Text); Read-DevBoxConfig $path }

    It 'reports a missing file' {
        (Read-DevBoxConfig (Join-Path $TestDrive 'none.json')).Status | Should Be 'Missing'
    }
    It 'fills in defaults' {
        $r = Read-Text '{"devBoxName":"box","devCenter":"dc","project":"proj"}'
        $r.Status | Should Be 'Ok'
        $r.Config.userId | Should Be 'me'
        $r.Config.pollSeconds | Should Be 10
        $r.Config.pollTimeoutSeconds | Should Be 300
        $r.Config.showMascot | Should Be $true
    }
    It 'names a missing required value' {
        $r = Read-Text '{"devBoxName":"box","devCenter":"dc"}'
        $r.Status | Should Be 'Incomplete'
        $r.Message | Should Match 'project'
    }
    It 'reports malformed JSON with the path' {
        $r = Read-Text '{"devBoxName": '
        $r.Status | Should Be 'Invalid'
        $r.Message.Contains($path) | Should Be $true
    }
    It 'treats an empty file as invalid' { (Read-Text '').Status | Should Be 'Invalid' }
    It 'rejects shell metacharacters' {
        (Read-Text '{"devBoxName":"a&calc","devCenter":"dc","project":"p"}').Status | Should Be 'Invalid'
        (Read-Text '{"devBoxName":"%PATH%","devCenter":"dc","project":"p"}').Status | Should Be 'Invalid'
    }
    It 'rejects bad polling values' {
        (Read-Text '{"devBoxName":"b","devCenter":"dc","project":"p","pollSeconds":0}').Status | Should Be 'Invalid'
        (Read-Text '{"devBoxName":"b","devCenter":"dc","project":"p","pollTimeoutSeconds":"soon"}').Status | Should Be 'Invalid'
    }
    It 'reads back what it saved' {
        $saved = (Read-Text '{"devBoxName":"box","devCenter":"dc","project":"proj","showMascot":false}').Config
        Save-DevBoxConfig $path $saved
        $r = Read-DevBoxConfig $path
        $r.Status | Should Be 'Ok'
        $r.Config.project | Should Be 'proj'
        $r.Config.showMascot | Should Be $false
    }
    It 'accepts the shipped example' {
        (Read-DevBoxConfig "$root\config.example.json").Status | Should Be 'Ok'
    }
}
