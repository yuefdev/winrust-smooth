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

$script:state = @{reshell=$true; topbar=$false}
$script:failOnce = $false
$script:skipOnce = $false
function Get-BarTasks { return $script:state.Clone() }
function Set-BarFlag([string]$Name, [bool]$Enabled) {
    if ($script:failOnce -and $Name -eq 'topbar') { $script:failOnce = $false; throw 'simulated failure' }
    if ($script:skipOnce) { $script:skipOnce = $false; return }
    $script:state[$Name] = $Enabled
}
$off = @{reshell=$false; topbar=$false}
$file = Join-Path ([IO.Path]::GetTempPath()) ("winrust-test-" + [guid]::NewGuid() + '.json')
try {
    Assert-Throws { Read-BarBackup $file } 'no guessed defaults'
    Save-BarBackup $file (Get-BarTasks)
    Assert-Throws { Save-BarBackup $file $off } 'never overwrite backup'
    Set-BarTasks (Get-BarTasks) $off
    Assert-True (!$script:state.topbar -and !$script:state.reshell) 'disable both'
    Set-BarTasks (Get-BarTasks) (Read-BarBackup $file)
    Assert-True (!$script:state.topbar -and $script:state.reshell) 'restore mixed state'
    [IO.File]::WriteAllText($file, '{"topbar":"false","reshell":true}')
    Assert-Throws { Read-BarBackup $file } 'reject non-boolean backup'
    $script:state.topbar = $true
    $script:failOnce = $true
    Assert-Throws { Set-BarTasks (Get-BarTasks) $off } 'surface second task error'
    Assert-True ($script:state.topbar -and $script:state.reshell) 'roll back first task'
    $script:skipOnce = $true
    Assert-Throws { Set-BarTasks (Get-BarTasks) $off } 'detect silent failure'
    Assert-True ($script:state.topbar -and $script:state.reshell) 'roll back after verification'
} finally {
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
}
