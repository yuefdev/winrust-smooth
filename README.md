![WinRust desktop. Smooth taskbar.](docs/cover.svg)

# WinRust + Smooth

[**Türkçe rehber**](docs/TR.md) · [Download ZIP](https://github.com/yuefdev/winrust-smooth/archive/refs/heads/main.zip) · [Windows tests](https://github.com/yuefdev/winrust-smooth/actions)

Keep the WinRust desktop and file manager with Smooth as your only bottom bar. This independent PowerShell utility changes startup for your Windows account. Both apps must already be installed.

**Still seeing two bars after using the first version?** Download the current version and run `UseSmooth` again. Keep your v1 backup. A third startup task, [`rs-overlay`](https://github.com/HuhDept/WinRust/blob/v0.8.9/plugins/rs-shell/src/overlay.rs#L95-L106), launches the WinRust bar and its recovery process directly, even when their own tasks are disabled. [ReShell](https://github.com/HuhDept/WinRust/blob/v0.8.9/ReShell/src/watchdog.rs#L109-L154) can also bring the bar back when [Smooth hides the Windows taskbar](https://github.com/fursonek/smooth/blob/v0.5.0/crates/platform/src/taskbar.rs#L91-L120).

## What starts at sign-in

| Startup item | After `UseSmooth` |
| --- | --- |
| `topbar`, `reshell`, `rs-overlay` | Disabled. The original task definitions stay in place. |
| `WinRust-DesktopOnly` | After 4 seconds, runs `rust-explorer.exe --desktop` when the overlay task is installed. |
| `Smooth-Taskbar` | After 6 seconds, runs the installed `smooth.exe` with normal user rights. |
| Smooth's usual Run entry | Removed to avoid launching Smooth twice. Leave **Start with Windows** off in Smooth. |

The delays are requests to Windows Task Scheduler. Actual launch times can vary. Without `rs-overlay`, its desktop recovery, shell hotkeys and WinRust Night Light scheduling may be unavailable. Explorer remains responsible for the Windows shell. A second Smooth process with `--watch` is its recovery helper.

## Check and apply

1. Use Windows 11 x64, PowerShell 5.1 or 7, [WinRust](https://github.com/HuhDept/WinRust) and [Smooth](https://github.com/fursonek/smooth) in their standard locations. Open Smooth once. Under **Settings → General**, enable **Replace the taskbar**. Under **Bar → Place on the screen**, select **Bottom**.
2. Extract the ZIP or clone the repo. Review [WinRust-Smooth.ps1](WinRust-Smooth.ps1) and [Taskbar.ps1](Taskbar.ps1). Keep them together and open PowerShell in that folder.
3. Check your current settings and preview the changes without writing anything.

```powershell
.\WinRust-Smooth.ps1
.\WinRust-Smooth.ps1 UseSmooth -WhatIf
```

If `ReadyForNextLogon` is already `True`, the checked startup settings match. Otherwise, open PowerShell **as administrator under the same Windows account** in that folder and run the following.

```powershell
.\WinRust-Smooth.ps1 UseSmooth
```

**Sign out and back in when ready.** The tool leaves running apps alone. Run the check again. With the overlay installed, expect three disabled WinRust tasks, two enabled replacements and `SmoothRunEntry = Missing`. Check visually for a single bar. Repeat after WinRust updates if the old bar returns.

## Undo

Quit Smooth, then preview and restore from the same account in an elevated PowerShell window.

```powershell
.\WinRust-Smooth.ps1 Restore -WhatIf
.\WinRust-Smooth.ps1 Restore
```

If Smooth previously started through its Run entry, restoring brings that entry back too. To use WinRust alone, turn off **Start with Windows** in Smooth after restoring, quit it and sign out and back in.

- The first change saves the startup states in `%LOCALAPPDATA%\winrust-smooth-v2.json`. Reapplying keeps that backup. Restore also honors the original `topbar` and `reshell` values from `winrust-smooth-v1.json` if present. It removes the backups after verification. Without a backup it stops.
- Changes are verified. On failure, the tool attempts rollback and keeps the backup. An unrecognized task definition or custom Smooth Run command stops the operation. If `rs-overlay` is absent, the tool skips the desktop replacement.
- This targets the current user's standard root tasks and `%LOCALAPPDATA%\Programs\Smooth\smooth.exe`. Other launchers, portable installations and custom shells are outside the check. The utility never downloads executables or edits Smooth's configuration.

## Verification

We checked this startup layout on Windows 11 Insider build 26300 with WinRust 0.8.9 and Smooth 0.5.0. We started the tasks manually, observed one visible bar and verified the read-only check. A full sign-out and sign-in cycle remains unverified. [Tests](tests/Tests.ps1) build task definitions and simulate changes, failures, migration and rollback. Run `.\tests\Tests.ps1` without elevation. The cover is an illustration.
