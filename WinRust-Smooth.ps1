#requires -Version 5.1
<#
.SYNOPSIS
Checks Smooth and the two WinRust taskbar logon tasks for the current user.
.EXAMPLE
.\WinRust-Smooth.ps1
.EXAMPLE
.\WinRust-Smooth.ps1 UseSmooth -WhatIf
.EXAMPLE
.\WinRust-Smooth.ps1 Restore
#>
[CmdletBinding(SupportsShouldProcess)]
param([ValidateSet('Check','UseSmooth','Restore')][string]$Mode = 'Check')

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Taskbar.ps1')

$backup = Join-Path $env:LOCALAPPDATA 'winrust-smooth-v1.json'
$current = Get-BarTasks
$ready = Get-SmoothReadiness
[pscustomobject]@{
    SmoothStartsAtLogon = $ready.Startup
    ReplacesTaskbar     = $ready.Replace
    BottomEdge          = $ready.Bottom
    TopbarEnabled       = $current.topbar
    ReShellEnabled      = $current.reshell
    BackupAvailable     = Test-Path -LiteralPath $backup -PathType Leaf
}

if ($Mode -eq 'Check') { return }
if ($Mode -eq 'UseSmooth') {
    if (!$ready.Startup -or !$ready.Replace -or !$ready.Bottom) {
        throw 'Check Smooth startup, replacement and bottom placement. See README for the supported install layout.'
    }
    if (!$current.reshell -and !$current.topbar) {
        Write-Host 'Both logon tasks are already disabled. Nothing changed.'
        return
    }
    if (Test-Path -LiteralPath $backup) {
        throw 'A backup already exists. Run Restore before applying again.'
    }
    $target = @{reshell = $false; topbar = $false}
} else {
    $target = Read-BarBackup $backup
}
if (!$PSCmdlet.ShouldProcess('WinRust logon tasks and local backup', "$Mode (reshell=$($target.reshell), topbar=$($target.topbar))")) { return }
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if (!([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Open PowerShell as administrator using the same Windows account.'
}
if ($Mode -eq 'UseSmooth') {
    Save-BarBackup $backup $current
}
Set-BarTasks $current $target
if ($Mode -eq 'Restore') { Remove-Item -LiteralPath $backup -ErrorAction Stop }
Write-Host 'Saved and checked. Sign out and back in when ready. Running apps were left alone.'
