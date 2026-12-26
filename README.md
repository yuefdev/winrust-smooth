![WinRust desktop. Smooth taskbar.](docs/cover.svg)

# WinRust + Smooth

[**Türkçe rehber**](docs/TR.md) · [Download ZIP](https://github.com/yuefdev/winrust-smooth/archive/refs/heads/main.zip) · [Tests](https://github.com/yuefdev/winrust-smooth/actions)

Want WinRust's desktop and file manager with Smooth as your only bottom bar? This small PowerShell tool checks your setup and can disable the two WinRust logon tasks that bring a competing bar back.

**Why two tasks?** Smooth [hides the Windows taskbar](https://github.com/fursonek/smooth/blob/v0.5.0/crates/platform/src/taskbar.rs#L91-L120). When WinRust's own bar is absent, [ReShell interprets that hidden taskbar as a failure](https://github.com/HuhDept/WinRust/blob/v0.8.9/ReShell/src/watchdog.rs#L109-L154). It can restore the Windows bar and launch `topbar` again. Disabling `topbar` alone leaves that recovery loop running.

## Before you switch

- Use Windows 11 x64, PowerShell 5.1 or 7, and the standard [WinRust](https://github.com/HuhDept/WinRust) and [Smooth](https://github.com/fursonek/smooth) installations. This project ships neither app. If security software blocks an app, resolve the warning with its publisher before proceeding.
- In **Smooth → Settings → General**, turn on **Start with Windows** and **Replace the taskbar**. Under **Bar → Place on the screen**, choose **Bottom**. Confirm Smooth opens normally.
- Extract the ZIP, review [WinRust-Smooth.ps1](WinRust-Smooth.ps1) and [Taskbar.ps1](Taskbar.ps1), then open PowerShell in that folder. Keep both files together.

You can also clone the repository with Git. If your organization restricts script execution, follow its policy.

~~~powershell
git clone https://github.com/yuefdev/winrust-smooth.git
Set-Location winrust-smooth
~~~

## 1. Check without changing anything

```powershell
.\WinRust-Smooth.ps1
.\WinRust-Smooth.ps1 UseSmooth -WhatIf
```

| Check | Expected for a Smooth-only setup |
| --- | --- |
| `SmoothStartsAtLogon` | True · installed executable and enabled Run entry |
| `ReplacesTaskbar` / `BottomEdge` | True · both Smooth options are set |
| `TopbarEnabled` / `ReShellEnabled` | False · neither WinRust bar task starts at logon |
| `BackupAvailable` | True after this tool changes either task |

Already have both tasks disabled? There is nothing to apply. The tool leaves existing settings alone.

## 2. Apply at next sign-in

Open PowerShell **as administrator under the same account** in the extracted folder.

```powershell
.\WinRust-Smooth.ps1 UseSmooth
```

The command prints the initial state, saves the two enabled flags to `%LOCALAPPDATA%\winrust-smooth-v1.json`, then disables and verifies the tasks. If a change fails it attempts to roll back and keeps the backup. **Sign out and back in when ready**, then run the check again. Current processes stay open until you sign out.

## 3. Return to your previous setup

Turn off **Start with Windows** in Smooth and quit it. From the same elevated PowerShell session or account, run the following and sign out and back in.

```powershell
.\WinRust-Smooth.ps1 Restore
```

Restore reads the saved flags, verifies the result and removes the backup. It never guesses the original settings. If the Windows taskbar stays hidden after quitting Smooth, the upstream recovery command is `& "$env:LOCALAPPDATA\Programs\Smooth\smooth.exe" --restore`.

## Compatibility and limits

- The check recognizes Smooth's standard `%LOCALAPPDATA%\Programs\Smooth\smooth.exe` installation, its `HKCU` Run entry and the literal settings written to `Smooth\config.toml`. Portable builds and custom startup commands are outside this check.
- Only the current account's root tasks `\topbar` and `\reshell` with a single logon trigger and expected executables under `%ProgramFiles%\topbar` are supported. An unexpected definition stops the operation. Leave unrelated tasks intact.
- No downloads, shell replacement, process termination or edits to Smooth's configuration. WinRust updates can recreate tasks. Recheck after updating.
- Observed on Windows 11 Insider build 26300 with WinRust 0.8.9 and Smooth 0.5.0. We verified the live status and Smooth's quit/relaunch behavior. The write and rollback logic uses simulated tasks in [tests](tests/Tests.ps1). A full sign-out cycle has not been tested.

Run `.\tests\Tests.ps1` locally without administrator rights. This is an independent community utility. The cover is an illustration.
