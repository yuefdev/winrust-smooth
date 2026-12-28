# Loaded by Tests.ps1. No real tasks or Run entries are written.
$overlayXml = $xmlText.Replace("$env:ProgramFiles\topbar\topbar.exe",$barSpecs['rs-overlay'].Exe).Replace('</Exec>', '<Arguments>--overlay</Arguments></Exec>')
Assert-True (Test-BarDefinition $overlayXml 'rs-overlay' 'test-sid' 'PC\demo') 'recognize rs-shell --overlay'
Assert-True (!(Test-BarDefinition ($overlayXml.Replace('--overlay','--other')) 'rs-overlay' 'test-sid' 'PC\demo')) 'reject unrelated rs-shell mode'
$smoothExe = $barSpecs[$smoothTask].Exe
Assert-True ((Get-RunMode $null $smoothExe) -eq 'Missing') 'no Run entry'
Assert-True ((Get-RunMode $smoothExe $smoothExe) -eq 'Plain') 'unquoted Run entry'
Assert-True ((Get-RunMode ('"'+$smoothExe+'"') $smoothExe) -eq 'Quoted') 'quoted Run entry'
Assert-Throws { Get-RunMode "$smoothExe --try" $smoothExe } 'preserve custom command'

# Build real CIM objects without registering them. Inspect the requested actions.
foreach ($name in $desktopTask,$smoothTask) {
    $r = New-BarRegistration $name

    $spec = $barSpecs[$name]
    $delay = if ($name -eq 'Smooth-Taskbar') { 'PT6S' } else { 'PT4S' }
    $arg = if ($name -eq 'Smooth-Taskbar') { '' } else { '--desktop' }
    Assert-True ($r.TaskName -eq $name -and $r.TaskPath -eq '\' -and $r.Trigger.Delay -eq $delay) "$name logon delay"
    Assert-True ($r.Principal.RunLevel -eq 'Limited' -and $r.Principal.LogonType -eq 'Interactive' -and $r.Trigger.UserId -eq $r.Principal.UserId) "$name user rights"
    Assert-True ($r.Action.Execute -eq $spec.Exe -and [string]$r.Action.Arguments -eq $arg -and $r.Settings.MultipleInstances -eq 'IgnoreNew') "$name command and instance policy"
    $managed = $xmlText.Replace('<Principals>',"<RegistrationInfo><Description>$($spec.Description)</Description></RegistrationInfo><Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><ExecutionTimeLimit>PT0S</ExecutionTimeLimit></Settings><Principals>")
    $managed = $managed.Replace('<LogonTrigger>',"<LogonTrigger><Delay>$delay</Delay>").Replace("$env:ProgramFiles\topbar\topbar.exe",$spec.Exe)
    $managed = $managed.Replace('</Exec>',"<WorkingDirectory>$(Split-Path $spec.Exe)</WorkingDirectory><Arguments>$arg</Arguments></Exec>")
    Assert-True (Test-BarDefinition $managed $name 'test-sid' 'PC\demo') "recognize $name"
    Assert-True (!(Test-BarDefinition ($managed.Replace($delay,'PT45S')) $name 'test-sid' 'PC\demo')) "reject wrong delay for $name"
    Assert-True (!(Test-BarDefinition ($managed.Replace('</Principal>','<RunLevel>HighestAvailable</RunLevel></Principal>')) $name 'test-sid' 'PC\demo')) "reject elevated $name"
}

$initial = @{reshell=$true; topbar=$true; 'rs-overlay'=$true; 'WinRust-DesktopOnly'='Missing'; 'Smooth-Taskbar'='Missing'; SmoothRun='Quoted'}
$script:state = $initial.Clone()
$script:failOnce = ''
$script:skipOnce = ''
$script:writes = 0
function Get-BarTasks { return $script:state.Clone() }
function Set-BarValue([string]$Name, $Old, $Value) {
    $script:writes++
    if ($script:failOnce -eq $Name) { $script:failOnce = ''; throw 'simulated failure' }
    if ($script:skipOnce -eq $Name) { $script:skipOnce = ''; return }
    $script:state[$Name] = $Value
}
$file = Join-Path ([IO.Path]::GetTempPath()) ("winrust-test-" + [guid]::NewGuid() + '.json')
try {
    Assert-Throws { Read-BarBackup $file } 'no guessed defaults'
    Save-BarBackup $file (Get-BarTasks)
    Assert-Throws { Save-BarBackup $file $initial } 'never overwrite backup'
    $target = Get-SmoothTarget $initial
    Set-BarTasks (Get-BarTasks) $target
    Assert-True (!$script:state.topbar -and !$script:state.reshell -and !$script:state['rs-overlay']) 'disable all three tasks'
    Assert-True ($script:state[$desktopTask] -eq $true -and $script:state[$smoothTask] -eq $true -and $script:state.SmoothRun -eq 'Missing') 'separate desktop and Smooth without Run duplicate'
    $script:writes = 0
    Set-BarTasks (Get-BarTasks) (Get-SmoothTarget (Get-BarTasks))
    Assert-True ($script:writes -eq 0) 'idempotent second application'
    Set-BarTasks (Get-BarTasks) (Read-BarBackup $file)
    Assert-True (!(Get-BarChanges $initial (Get-BarTasks))) 'restore original tasks and Run value'
    $mixed = $initial.Clone()
    $mixed[$desktopTask] = $false
    $mixed[$smoothTask] = $true
    $mixed.topbar = $false
    $mixed.SmoothRun = 'Missing'
    $script:state = $mixed.Clone()
    Set-BarTasks (Get-BarTasks) $target
    Set-BarTasks (Get-BarTasks) $mixed
    Assert-True (!(Get-BarChanges $mixed (Get-BarTasks))) 'preserve pre-existing replacement tasks'
    $oldSetup = $initial.Clone()
    $oldSetup.reshell = $false
    $oldSetup.topbar = $false
    Assert-True ('rs-overlay' -in (Get-BarChanges $oldSetup (Get-SmoothTarget $oldSetup))) 'detect overlay after v1'
    $oldSetup['rs-overlay'] = 'Missing'
    $standalone = Get-SmoothTarget $oldSetup
    Assert-True ($standalone[$desktopTask] -eq 'Missing' -and $standalone['rs-overlay'] -eq 'Missing') 'leave systems without the overlay alone'
    [IO.File]::WriteAllText($file, '{"topbar":false,"reshell":true}')
    $legacy = Read-BarBackup $file -Legacy
    Assert-True (!$legacy.topbar -and $legacy.reshell) 'read mixed v1 backup'
    $merged = Get-BarRestoreTarget $target $initial $legacy
    Assert-True (!$merged.topbar -and $merged.reshell -and $merged['rs-overlay'] -and $merged.SmoothRun -eq 'Quoted') 'one restore spans both versions'
    $legacyOnly = Get-BarRestoreTarget $target $null $legacy
    Assert-True (!$legacyOnly.topbar -and $legacyOnly.reshell -and !$legacyOnly['rs-overlay'] -and $legacyOnly[$desktopTask]) 'v1 restore leaves other fields unchanged'
    Assert-Throws { Get-BarRestoreTarget $target $null $null } 'no restore without backup'
    Assert-Throws { Read-BarBackup $file } 'reject incomplete v2 backup'
    [IO.File]::WriteAllText($file, '{"topbar":"false","reshell":true}')
    Assert-Throws { Read-BarBackup $file -Legacy } 'reject non-boolean v1 values'
    $invalid = $initial.Clone()
    $invalid.SmoothRun = 'arbitrary command'
    [IO.File]::WriteAllText($file, ($invalid | ConvertTo-Json))
    Assert-Throws { Read-BarBackup $file } 'reject commands from backup'
    foreach ($field in $barFields) {
        $script:state = $initial.Clone()
        $script:failOnce = $field
        Assert-Throws { Set-BarTasks (Get-BarTasks) $target } "report failure at $field"
        Assert-True (!(Get-BarChanges $initial (Get-BarTasks))) "rollback after $field failure"
    }
    $script:skipOnce = 'rs-overlay'
    Assert-Throws { Set-BarTasks (Get-BarTasks) $target } 'detect silent overlay failure'
    Assert-True (!(Get-BarChanges $initial (Get-BarTasks))) 'recover after failed verification'
} finally {
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
}
