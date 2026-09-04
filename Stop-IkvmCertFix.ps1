<#
Stops the background watcher started by Start-IkvmCertFix.ps1.
#>
$root = $PSScriptRoot
$pidFile = Join-Path $root 'watcher.pid'

if (-not (Test-Path $pidFile)) {
    Write-Host 'No watcher.pid found - nothing appears to be running.'
    exit 0
}

$procId = Get-Content $pidFile
if ($procId -and (Get-Process -Id $procId -ErrorAction SilentlyContinue)) {
    Stop-Process -Id $procId -Force
    Write-Host "Stopped watcher (PID $procId)."
} else {
    Write-Host "Watcher process (PID $procId) was not running."
}

Remove-Item $pidFile -Force -ErrorAction SilentlyContinue
