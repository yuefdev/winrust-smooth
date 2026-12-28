# Only these root tasks can be changed. Never use a command or path from a backup.
$desktopTask = 'WinRust-DesktopOnly'
$smoothTask = 'Smooth-Taskbar'
$barSpecs = @{
    'reshell' = @{Exe = "$env:ProgramFiles\topbar\reshell.exe"}
    'topbar' = @{Exe = "$env:ProgramFiles\topbar\topbar.exe"}
    'rs-overlay' = @{Exe = "$env:ProgramFiles\rust-explorer\rs-shell.exe"; Arg = '--overlay'}
    $desktopTask = @{
        Exe = "$env:ProgramFiles\rust-explorer\rust-explorer.exe"; Arg = '--desktop'; Delay = 'PT4S'
        Description = 'Start only the WinRust desktop without rs-shell, topbar or reshell.'
    }
    $smoothTask = @{
        Exe = "$env:LOCALAPPDATA\Programs\Smooth\smooth.exe"; Delay = 'PT6S'
        Description = 'Start the Smooth taskbar once after sign-in, without the delayed Run entry.'
    }
}
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$barFields = @($desktopTask, $smoothTask, 'rs-overlay', 'reshell', 'topbar', 'SmoothRun')

function Test-BarDefinition([xml]$Xml, [string]$Name, [string]$Sid, [string]$Account) {
    $spec = $barSpecs[$Name]
    if (!$spec) { return $false }
    $task = $Xml.Task
    $trigger = $task.Triggers.LogonTrigger
    $principal = $task.Principals.Principal
    $action = $task.Actions.Exec
    if ($task.Principals.ChildNodes.Count -ne 1 -or $principal.UserId -ne $Sid -or
        $principal.LogonType -ne 'InteractiveToken' -or $task.Triggers.ChildNodes.Count -ne 1 -or
        $trigger.UserId -notin $Account,$Sid -or $task.Actions.ChildNodes.Count -ne 1 -or
        $action.Command -ne $spec.Exe -or [string]$action.Arguments -cne [string]$spec.Arg) {
        return $false
    }
    if (!$spec.Delay) { return !$action.WorkingDirectory }
    # Existing replacements must match the same limited, single-user definition.
    return ($principal.RunLevel -in $null,'','LeastPrivilege' -and
        $action.WorkingDirectory -eq (Split-Path $spec.Exe) -and
        $trigger.Delay -eq $spec.Delay -and $trigger.Enabled -ne 'false' -and
        !$trigger.Repetition -and !$trigger.EndBoundary -and
        $task.Settings.MultipleInstancesPolicy -eq 'IgnoreNew' -and
        $task.Settings.ExecutionTimeLimit -eq 'PT0S' -and
        $task.RegistrationInfo.Description -ceq $spec.Description)
}

function Get-RunMode($Value, [string]$Exe) {
    if ($null -eq $Value) { return 'Missing' }
    if ($Value -is [string] -and $Value -eq ('"' + $Exe + '"')) { return 'Quoted' }
    if ($Value -is [string] -and $Value -eq $Exe) { return 'Plain' }
    throw 'Custom Smooth Run entry detected. No custom command can be managed.'
}

function Get-BarTasks {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $names = @(Get-ScheduledTask -TaskPath '\' -ErrorAction Stop | Select-Object -ExpandProperty TaskName)
    $state = @{}
    foreach ($name in $barSpecs.Keys) {
        if ($name -notin $names) {
            if ($name -in 'topbar','reshell') { throw "Missing WinRust task: $name" }
            $state[$name] = 'Missing'
            continue
        }
        [xml]$xml = Export-ScheduledTask -TaskPath '\' -TaskName $name -ErrorAction Stop
        if (!(Test-BarDefinition $xml $name $identity.User.Value $identity.Name)) {
            throw "Unexpected task definition for $name. Check the account, action and trigger."
        }
        $state[$name] = $xml.Task.Settings.Enabled -ne 'false'
    }
    $run = if (Test-Path -LiteralPath $runKey) { (Get-ItemProperty -LiteralPath $runKey -ErrorAction Stop).Smooth }
    $state.SmoothRun = Get-RunMode $run $barSpecs[$smoothTask].Exe
    return $state
}

function New-BarRegistration([string]$Name) {
    $spec = $barSpecs[$Name]
    if (!$spec.Delay) { throw "Cannot create task $Name." }
    $account = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $account
    $trigger.Delay = $spec.Delay
    $principal = New-ScheduledTaskPrincipal -UserId $account -LogonType Interactive -RunLevel Limited
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([timespan]::Zero) -MultipleInstances IgnoreNew
    $params = @{Execute = $spec.Exe; WorkingDirectory = Split-Path $spec.Exe}
    if ($spec.Arg) { $params.Argument = $spec.Arg }
    $action = New-ScheduledTaskAction @params
    return @{
        TaskName = $Name; TaskPath = '\'; Principal = $principal; Trigger = $trigger
        Settings = $settings; Action = $action; Description = $spec.Description
    }
}

function Set-BarValue([string]$Name, $Old, $Value) {
    if ($Name -eq 'SmoothRun') {
        $exe = $barSpecs[$smoothTask].Exe
        $run = if (Test-Path -LiteralPath $runKey) { (Get-ItemProperty -LiteralPath $runKey -ErrorAction Stop).Smooth }
        $present = Get-RunMode $run $exe
        if ($present -ne $Old) { throw 'Smooth startup changed during the operation.' }
        if ($Value -eq 'Missing') {
            Remove-ItemProperty -LiteralPath $runKey -Name Smooth -ErrorAction Stop
        } else {
            $command = if ($Value -eq 'Quoted') { '"' + $exe + '"' } else { $exe }
            if (!(Test-Path -LiteralPath $runKey)) { New-Item -Path $runKey -ErrorAction Stop | Out-Null }
            New-ItemProperty -LiteralPath $runKey -Name Smooth -PropertyType String -Value $command -Force -ErrorAction Stop | Out-Null
        }
        return
    }
    if (!$barSpecs.ContainsKey($Name)) { throw 'Unknown task.' }
    if ($Value -is [string]) {
        if ($Value -ne 'Missing' -or !$barSpecs[$Name].Delay) { throw "Cannot delete $Name." }
        Unregister-ScheduledTask -TaskName $Name -TaskPath '\' -Confirm:$false -ErrorAction Stop
        return
    }
    if ($Old -is [string]) {
        $registration = New-BarRegistration $Name
        Register-ScheduledTask @registration -ErrorAction Stop | Out-Null
        if ($Value) { return }
    }
    if ($Value) {
        Enable-ScheduledTask -TaskName $Name -TaskPath '\' -ErrorAction Stop | Out-Null
    } else {
        Disable-ScheduledTask -TaskName $Name -TaskPath '\' -ErrorAction Stop | Out-Null
    }
}

function Get-SmoothTarget([hashtable]$Current) {
    $target = $Current.Clone()
    $target.reshell = $false
    $target.topbar = $false
    if ($Current['rs-overlay'] -is [bool]) {
        $target['rs-overlay'] = $false
        $target[$desktopTask] = $true
    }
    $target[$smoothTask] = $true
    $target.SmoothRun = 'Missing'
    return $target
}

function Get-BarRestoreTarget([hashtable]$Current, [hashtable]$Saved, [hashtable]$Legacy) {
    if (!$Saved -and !$Legacy) { throw 'No saved state for this account. Nothing changed.' }
    $target = if ($Saved) { $Saved.Clone() } else { $Current.Clone() }
    if ($Legacy) {
        $target.reshell = $Legacy.reshell
        $target.topbar = $Legacy.topbar
    }
    return $target
}

# Booleans and the string 'Missing' must be compared by type. PowerShell converts
# a non-empty string to true when the left operand is a Boolean.
function Get-BarChanges([hashtable]$Before, [hashtable]$After) {
    foreach ($name in $barFields) {
        if (![object]::Equals($Before[$name], $After[$name])) { $name }
    }
}

function Set-BarTasks([hashtable]$Before, [hashtable]$After) {
    $attempted = @()
    try {
        foreach ($name in (Get-BarChanges $Before $After)) {
            $actual = Get-BarTasks
            if (![object]::Equals($actual[$name], $Before[$name])) { throw "Concurrent change to $name." }
            $attempted = @($name) + $attempted
            Set-BarValue $name $Before[$name] $After[$name]
        }
        $failed = @(Get-BarChanges (Get-BarTasks) $After)
        if ($failed.Count) { throw "Verification failed for $failed." }
    } catch {
        $failure = $_
        foreach ($name in $attempted) {
            try {
                $now = (Get-BarTasks)[$name]
                if (![object]::Equals($now, $Before[$name])) { Set-BarValue $name $now $Before[$name] }
            } catch { Write-Warning "Could not roll back $name. Check startup settings." }
        }
        throw "Startup change failed. Backup retained. $failure"
    }
}

function Save-BarBackup([string]$Path, [hashtable]$Flags) {
    $data = [Text.Encoding]::UTF8.GetBytes(($Flags | ConvertTo-Json -Compress))
    $stream = [IO.File]::Open($Path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try { $stream.Write($data, 0, $data.Length) } finally { $stream.Dispose() }
}

function Read-BarBackup([string]$Path, [switch]$Legacy) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { throw 'No saved startup state.' }
    $data = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    $fields = if ($Legacy) { @('reshell','topbar') } else { $barFields }
    if (@($data.PSObject.Properties).Count -ne $fields.Count) { throw 'Invalid backup schema.' }
    $result = @{}
    foreach ($name in $fields) {
        $v = $data.$name
        if ($name -eq 'SmoothRun') {
            if ($v -isnot [string] -or $v -cnotin 'Missing','Plain','Quoted') { throw 'Invalid Run backup.' }
        } elseif ($v -isnot [bool] -and ($name -in 'reshell','topbar' -or $v -isnot [string] -or $v -cne 'Missing')) {
            throw "Invalid backup field $name."
        }
        $result[$name] = $v
    }
    return $result
}

# Read only the literal settings written by Smooth. Other TOML layouts fail closed.
function Get-SmoothFlags([string[]]$Lines) {
    $section = ''
    $replace = @()
    $bottom = @()
    foreach ($line in $Lines) {
        if ($line -match '^\s*\[') { $section = $line.Trim() }
        if ($section -ceq '[general]' -and $line -cmatch '^\s*replace_taskbar\s*=') {
            $replace += ($line -cmatch '^\s*replace_taskbar\s*=\s*true\s*(#.*)?$')
        }
        if ($section -ceq '[bar]' -and $line -cmatch '^\s*edge\s*=') {
            $bottom += ($line -cmatch '^\s*edge\s*=\s*"bottom"\s*(#.*)?$')
        }
    }
    return @{
        Replace = ($replace.Count -eq 1 -and $replace[0])
        Bottom = ($bottom.Count -eq 1 -and $bottom[0])
    }
}
