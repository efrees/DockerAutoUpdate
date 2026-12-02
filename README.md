# Docker Desktop Auto-Update

Keeps Docker Desktop current without needing the user to trigger updates through the UI.
A scheduled task runs at each Windows logon, waits for Docker Desktop to be running, and
if an update is available applies it quietly with `docker desktop update --quiet`.
Docker Desktop restarts during the update (about 2–3 minutes).

## Files

| File | Purpose |
|---|---|
| `Update-DockerDesktop.ps1` | The updater the task runs. `-CheckOnly` reports without updating. |
| `Install.ps1` | Copies the updater to `%LOCALAPPDATA%\DockerAutoUpdate` and registers the logon task. Re-runnable. |
| `Uninstall.ps1` | Removes the task; `-RemoveFiles` also deletes the install folder. |

## Requirements

- Windows 10/11 with Docker Desktop installed in the default location.
- A Docker Desktop version that has `docker desktop update` (`docker desktop update --help` succeeds).
- No administrator rights. Install as the user who uses Docker Desktop.

## Install

From this folder, in PowerShell (start Docker Desktop first if you want the check to run):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -RunNow
```

`-RunNow` does a check-only pass and prints whether an update is available. It
never applies one. Optional parameters: `-DelayMinutes` (default 1),
`-TimeoutMinutes` (default 10), `-InstallDir`, `-TaskName`.

## Verify

```powershell
Get-ScheduledTask 'Docker Desktop Auto-Update' | Get-ScheduledTaskInfo
Get-Content "$env:LOCALAPPDATA\DockerAutoUpdate\update.log" -Tail 20
```

A healthy run logs either `No update to apply.` or `Update succeeded: <old> -> <new>.`

## Uninstall

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Uninstall.ps1 -RemoveFiles
```

## Notes for Claude

If a developer asks you to install this package:

1. Read all three `.ps1` files before running anything.
2. Confirm Docker Desktop is installed and `docker desktop update --help` exits 0. If it fails, have the developer update Docker Desktop once by hand.
3. Run `Install.ps1 -RunNow` from this folder as the current user. Do not run it elevated: the task must belong to the developer's own account.
4. Show the developer the task status and the log tail from **Verify**.
5. Do not run `Update-DockerDesktop.ps1` without `-CheckOnly` or start the task by hand unless the developer agrees. Either one may restart Docker Desktop and stop running containers.
