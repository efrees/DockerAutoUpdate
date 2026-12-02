<#
  Waits for Docker Desktop to report "running", then applies any available
  Docker Desktop update quietly. Meant to run from a logon scheduled task
  (see Install.ps1).

  -CheckOnly       Report whether an update is available, but don't apply it.
  -TimeoutMinutes  How long to wait for Docker to start before giving up.
  -SettleSeconds   Extra wait after Docker reports running.

  Log: update.log, next to this script.
#>
param(
    [switch]$CheckOnly,
    [int]$TimeoutMinutes = 10,
    [int]$SettleSeconds = 30
)

$ErrorActionPreference = 'Continue'
$dir     = Split-Path -Parent $MyInvocation.MyCommand.Path
$logFile = Join-Path $dir 'update.log'
$desktopExe = 'C:\Program Files\Docker\Docker\Docker Desktop.exe'

function Write-Log([string]$msg) {
    $line = '{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $msg
    Add-Content -Path $logFile -Value $line
    Write-Output $line
}

# Keep the log small: trim to the last 500 lines.
if ((Test-Path $logFile) -and ((Get-Item $logFile).Length -gt 100KB)) {
    $tail = Get-Content $logFile -Tail 500
    Set-Content -Path $logFile -Value $tail
}

$docker = (Get-Command docker -ErrorAction SilentlyContinue).Source
if (-not $docker) { $docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe' }
if (-not (Test-Path $docker)) { Write-Log "docker.exe not found; skipping."; exit 1 }

function Get-DockerStatus {
    try {
        $raw = & $docker desktop status --format json 2>$null | Out-String
        if ($raw) { return ($raw | ConvertFrom-Json).Status }
    } catch { }
    return $null
}

function Get-DesktopVersion {
    if (Test-Path $desktopExe) { return (Get-Item $desktopExe).VersionInfo.ProductVersion }
    return 'unknown'
}

function Get-DesktopUptimeMinutes {
    $procs = Get-Process -Name 'Docker Desktop' -ErrorAction SilentlyContinue
    if (-not $procs) { return 0 }
    $oldest = ($procs | Sort-Object StartTime | Select-Object -First 1).StartTime
    return ((Get-Date) - $oldest).TotalMinutes
}

# Docker is ready when its engine is running. Docker Desktop's Resource Saver
# also stops an idle engine while the app stays up and can still update, so a
# responding app that has been up for 2+ minutes counts as ready too.
function Wait-DockerReady([int]$minutes) {
    $deadline = (Get-Date).AddMinutes($minutes)
    while ((Get-Date) -lt $deadline) {
        $status = Get-DockerStatus
        if ($status -eq 'running') { return $true }
        if ($status -and (Get-DesktopUptimeMinutes) -ge 2) {
            Write-Log "Docker Desktop is up but its engine is '$status' (likely Resource Saver). Proceeding."
            return $true
        }
        Start-Sleep -Seconds 10
    }
    return $false
}

# Wait for Docker Desktop to be running, so we never race its startup.
Write-Log "Waiting up to $TimeoutMinutes min for Docker Desktop to be running."
if (-not (Wait-DockerReady $TimeoutMinutes)) {
    Write-Log "Docker Desktop is not running. Skipping this login."
    exit 0
}

# Give Docker a moment to finish settling after it reports running.
Start-Sleep -Seconds $SettleSeconds

$check = (& $docker desktop update --check-only 2>&1 | Out-String).Trim()
Write-Log "Check: $check"

if ($check -notmatch 'is available') {
    Write-Log "No update to apply."
    exit 0
}

if ($CheckOnly) {
    Write-Log "Check-only mode: not applying the update."
    exit 0
}

$before = Get-DesktopVersion
Write-Log "Applying update quietly from version $before. Docker Desktop will restart."
$out = (& $docker desktop update --quiet 2>&1 | Out-String).Trim()
$code = $LASTEXITCODE
# Docker restarts during the update, so the command often loses its connection
# and returns an error even when the update succeeded. Judge by the result.
Write-Log "Update command returned $code. Output: $out"

Start-Sleep -Seconds 15
if (-not (Wait-DockerReady $TimeoutMinutes)) {
    Write-Log "Docker Desktop did not come back within $TimeoutMinutes min. Check Docker manually."
    exit 1
}

$after = Get-DesktopVersion
if ($after -ne $before) {
    Write-Log "Update succeeded: $before -> $after."
    exit 0
}

Write-Log "Update did not apply: still on $before."
exit 1
