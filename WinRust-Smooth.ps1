#requires -Version 5.1
<#
.SYNOPSIS
Check startup, switch to the WinRust desktop with Smooth, or restore saved settings.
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
$backup = Join-Path $env:LOCALAPPDATA 'winrust-smooth-v2.json'
$legacy = Join-Path $env:LOCALAPPDATA 'winrust-smooth-v1.json'
$hasBackup = Test-Path -LiteralPath $backup -PathType Leaf
$hasLegacy = Test-Path -LiteralPath $legacy -PathType Leaf
$current = Get-BarTasks
$desired = Get-SmoothTarget $current
$changes = @(Get-BarChanges $current $desired)
$config = Join-Path $env:LOCALAPPDATA 'Smooth\config.toml'
$lines = if (Test-Path -LiteralPath $config -PathType Leaf) { Get-Content -LiteralPath $config -Encoding UTF8 }
$flags = Get-SmoothFlags $lines
$installed = Test-Path -LiteralPath $barSpecs[$smoothTask].Exe -PathType Leaf
$desktopOK = $current['rs-overlay'] -is [string] -or (Test-Path -LiteralPath $barSpecs[$desktopTask].Exe -PathType Leaf)
$ready = $installed -and $desktopOK -and $flags.Replace -and $flags.Bottom
[pscustomobject]@{
    ReadyForNextLogon    = $ready -and !$changes.Count
    SmoothInstalled      = $installed
    ReplacesTaskbar      = $flags.Replace
    BottomEdge           = $flags.Bottom
    TopbarEnabled        = $current.topbar
    ReShellEnabled       = $current.reshell
    OverlayEnabled       = $current['rs-overlay']
    DesktopOnlyTask      = $current[$desktopTask]
    SmoothTask           = $current[$smoothTask]
    SmoothRunEntry       = $current.SmoothRun
    BackupAvailable      = $hasBackup -or $hasLegacy
}
if ($Mode -eq 'Check') { return }

$old = $null
$saved = $null
if ($hasLegacy) { $old = Read-BarBackup $legacy -Legacy }
if ($hasBackup) {
    $saved = Read-BarBackup $backup
    if (($saved['rs-overlay'] -is [bool]) -ne ($current['rs-overlay'] -is [bool])) {
        throw 'The WinRust overlay installation changed. Review the saved configuration before proceeding.'
    }
}
if ($Mode -eq 'UseSmooth') {
    if (!$ready) { throw 'Check installed executables, taskbar replacement and bottom placement. See README.' }
    if (!$changes.Count) { Write-Host 'Already configured. Nothing changed.'; return }
    $target = $desired
} else {
    $target = Get-BarRestoreTarget $current $saved $old
}
$plan = foreach ($field in (Get-BarChanges $current $target)) {
    "$field=$($target[$field])"
}
if (!$PSCmdlet.ShouldProcess("Current account startup and backup", "$Mode ($($plan -join ', '))")) { return }

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
if (!([Security.Principal.WindowsPrincipal]::new($identity)).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Open PowerShell as administrator using the same Windows account.'
}
if ($Mode -eq 'UseSmooth' -and !$hasBackup) { Save-BarBackup $backup $current }
Set-BarTasks $current $target
if ($Mode -eq 'Restore') {
    if ($hasBackup) { Remove-Item -LiteralPath $backup -ErrorAction Stop }
    if ($hasLegacy) { Remove-Item -LiteralPath $legacy -ErrorAction Stop }
}
Write-Host 'Startup settings verified. Sign out and back in when ready. Running apps were left alone.'
