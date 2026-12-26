# Only the two root tasks from a standard, per-user WinRust logon setup.
function Test-BarDefinition([xml]$Xml, [string]$Name, [string]$Sid, [string]$Account) {
    $task = $Xml.Task
    $expected = Join-Path $env:ProgramFiles "topbar\$Name.exe"
    return ($Name -in 'topbar','reshell' -and
        $task.Principals.ChildNodes.Count -eq 1 -and
        $task.Principals.Principal.UserId -eq $Sid -and
        $task.Principals.Principal.LogonType -eq 'InteractiveToken' -and
        $task.Triggers.ChildNodes.Count -eq 1 -and
        $task.Triggers.LogonTrigger.UserId -in $Account,$Sid -and
        $task.Actions.ChildNodes.Count -eq 1 -and
        $task.Actions.Exec.Command -eq $expected -and
        !$task.Actions.Exec.Arguments -and !$task.Actions.Exec.WorkingDirectory)
}

function Get-BarTasks {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $flags = @{}
    foreach ($name in 'reshell','topbar') {
        [xml]$xml = Export-ScheduledTask -TaskPath '\' -TaskName $name -ErrorAction Stop
        if (!(Test-BarDefinition $xml $name $identity.User.Value $identity.Name)) {
            throw "Unrecognized task '$name'. Check the account, action and trigger in Task Scheduler."
        }
        # Task Scheduler omits Enabled when its default (true) applies.
        $flags[$name] = $xml.Task.Settings.Enabled -ne 'false'
    }
    return $flags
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

function Get-SmoothReadiness {
    $file = Join-Path $env:LOCALAPPDATA 'Smooth\config.toml'
    $exe = Join-Path $env:LOCALAPPDATA 'Programs\Smooth\smooth.exe'
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'
    $run = (Get-ItemProperty -LiteralPath "$key\Run" -Name Smooth -ErrorAction SilentlyContinue).Smooth
    $approval = (Get-ItemProperty -LiteralPath "$key\Explorer\StartupApproved\Run" -Name Smooth -ErrorAction SilentlyContinue).Smooth
    $lines = if (Test-Path -LiteralPath $file -PathType Leaf) {
        Get-Content -LiteralPath $file -Encoding UTF8
    }
    $flags = Get-SmoothFlags $lines
    $flags.Startup = ($run -in $exe,('"' + $exe + '"') -and
        (!$approval -or !($approval[0] -band 1)) -and (Test-Path -LiteralPath $exe -PathType Leaf))
    return $flags
}

function Save-BarBackup([string]$Path, [hashtable]$Flags) {
    $data = [Text.Encoding]::UTF8.GetBytes(($Flags | ConvertTo-Json -Compress))
    $stream = [IO.File]::Open($Path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try { $stream.Write($data, 0, $data.Length) } finally { $stream.Dispose() }
}

function Read-BarBackup([string]$Path) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { throw 'No saved task states for this account.' }
    $data = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    if ($data.reshell -isnot [bool] -or $data.topbar -isnot [bool] -or
        @($data.PSObject.Properties).Count -ne 2) { throw 'Invalid task backup.' }
    return @{ reshell = $data.reshell; topbar = $data.topbar }
}

function Set-BarFlag([string]$Name, [bool]$Enabled) {
    if ($Name -notin 'reshell','topbar') { throw 'Unknown task.' }
    if ($Enabled) {
        Enable-ScheduledTask -TaskName $Name -TaskPath '\' -ErrorAction Stop | Out-Null
    } else {
        Disable-ScheduledTask -TaskName $Name -TaskPath '\' -ErrorAction Stop | Out-Null
    }
}

function Set-BarTasks([hashtable]$Before, [hashtable]$After) {
    $attempted = @()
    try {
        foreach ($name in 'reshell','topbar') {
            if ($Before[$name] -eq $After[$name]) { continue }
            $attempted += $name
            Set-BarFlag $name $After[$name]
        }
        $actual = Get-BarTasks
        foreach ($name in 'reshell','topbar') {
            if ($actual[$name] -ne $After[$name]) { throw "Verification failed for $name." }
        }
    } catch {
        $failure = $_
        foreach ($name in $attempted) {
            try { Set-BarFlag $name $Before[$name] }
            catch { Write-Warning "Could not roll back $name. Check Task Scheduler." }
        }
        throw "Task change failed. Backup retained. $failure"
    }
}
