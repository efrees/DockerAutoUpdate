<#
  Removes the Docker Desktop auto-update scheduled task.

  -RemoveFiles  Also delete the install folder (script and log).
#>
param(
    [string]$InstallDir = (Join-Path $env:LOCALAPPDATA 'DockerAutoUpdate'),
    [string]$TaskName = 'Docker Desktop Auto-Update',
    [switch]$RemoveFiles
)

$ErrorActionPreference = 'Stop'

if (Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
    Write-Host "Removed scheduled task '$TaskName'."
} else {
    Write-Host "Scheduled task '$TaskName' not found."
}

if ($RemoveFiles -and (Test-Path $InstallDir)) {
    Remove-Item -Path $InstallDir -Recurse -Force
    Write-Host "Deleted $InstallDir."
}
