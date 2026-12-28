# No admin rights or installed apps needed. All task mutations use an in-memory fake.
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot '..\Taskbar.ps1')
function Assert-True([bool]$Condition, [string]$Label) {
    if (!$Condition) { throw "FAIL $Label" }
    Write-Host "PASS $Label"
}
function Assert-Throws([scriptblock]$Action, [string]$Label) {
    $failed = $false
    try { & $Action | Out-Null } catch { $failed = $true }
    Assert-True $failed $Label
}

$xmlText = @"
<Task xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
 <Principals><Principal><UserId>test-sid</UserId><LogonType>InteractiveToken</LogonType></Principal></Principals>
 <Triggers><LogonTrigger><UserId>PC\demo</UserId></LogonTrigger></Triggers>
 <Actions><Exec><Command>$env:ProgramFiles\topbar\topbar.exe</Command></Exec></Actions>
</Task>
"@
function Test-Fixture([xml]$Xml) { Test-BarDefinition $Xml 'topbar' 'test-sid' 'PC\demo' }
Assert-True (Test-Fixture $xmlText) 'expected action and user'
Assert-True (!(Test-Fixture ($xmlText.Replace('test-sid','other-sid')))) 'reject other account'
Assert-True (!(Test-Fixture ($xmlText.Replace('PC\demo','PC\other')))) 'reject other trigger'
Assert-True (!(Test-Fixture ($xmlText.Replace('topbar.exe','other.exe')))) 'reject other program'
Assert-True (!(Test-Fixture ($xmlText.Replace('</Exec>','<Arguments>--other</Arguments></Exec>')))) 'reject arguments'
Assert-True (!(Test-Fixture ($xmlText.Replace('</Actions>','<Exec/></Actions>')))) 'reject extra action'

$flags = Get-SmoothFlags @('[general]', 'replace_taskbar = true', '[bar]', 'edge = "bottom"')
Assert-True ($flags.Replace -and $flags.Bottom) 'read Smooth settings'
$flags = Get-SmoothFlags @('[general]', '# replace_taskbar = true', '[bar]', 'replace_taskbar = true', 'edge = "top"')
Assert-True (!$flags.Replace -and !$flags.Bottom) 'ignore comments and wrong sections'
$flags = Get-SmoothFlags @('[general]','replace_taskbar = true','replace_taskbar = false')
Assert-True (!$flags.Replace -and !$flags.Bottom) 'reject duplicate and missing options'
. (Join-Path $PSScriptRoot 'Startup.ps1')
