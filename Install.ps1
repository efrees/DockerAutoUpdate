<#
  Installs Update-DockerDesktop.ps1 for the current user and schedules it to
  run at every logon. Safe to re-run: it overwrites the script and replaces
  the task.

  -InstallDir      Where the script and its log live.
  -TaskName        Scheduled task name.
  -DelayMinutes    How long after logon the task starts.
  -TimeoutMinutes  How long the script waits for Docker Desktop to start.
  -RunNow          After installing, run a check-only pass and show the log.

  No administrator rights needed; run it as the user who uses Docker Desktop.
#>
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'DockerAutoUpdate'),
    [string]$TaskName = 'Docker Desktop Auto-Update',
    [int]$DelayMinutes = 1,
    [int]$TimeoutMinutes = 10,
    [switch]$RunNow
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'Update-DockerDesktop.ps1'
if (-not (Test-Path $source)) { throw "Update-DockerDesktop.ps1 not found next to Install.ps1." }

$docker = (Get-Command docker -ErrorAction SilentlyContinue).Source
if (-not $docker) { $docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe' }
if (-not (Test-Path $docker)) { throw "Docker Desktop is not installed (docker.exe not found)." }

# 'docker desktop update' only exists in recent Docker Desktop versions.
& $docker desktop update --help *> $null
if ($LASTEXITCODE -ne 0) {
    throw "This Docker Desktop is too old for 'docker desktop update'. Update it once by hand, then re-run Install.ps1."
}

New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
$script = Join-Path $InstallDir 'Update-DockerDesktop.ps1'
Copy-Item -Path $source -Destination $script -Force
Unblock-File -Path $script
Write-Host "Copied script to $script"

# WindowsIdentity gives the form Task Scheduler expects, including AzureAD\user.
$user = [Security.Principal.WindowsIdentity]::GetCurrent().Name
$log = Join-Path $InstallDir 'update.log'

$action = New-ScheduledTaskAction -Execute 'powershell.exe' `
    -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$script`" -TimeoutMinutes $TimeoutMinutes"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
$trigger.Delay = 'PT{0}M' -f $DelayMinutes
$settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 45) `
    -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings `
    -Principal $principal -Force `
    -Description "Waits for Docker Desktop to be running after login, then applies any available update quietly. Log: $log" |
    Out-Null
Write-Host "Scheduled task '$TaskName' registered for $user (runs $DelayMinutes min after logon)."

if ($RunNow) {
    Write-Host "Running a check-only pass (Docker Desktop must be running)..."
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -CheckOnly -TimeoutMinutes $TimeoutMinutes -SettleSeconds 0
}

Write-Host "Done. Log: $log"
