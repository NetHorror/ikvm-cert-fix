<#
Starts a background watcher that detects the iKVM Java client's bundled
stunnel.exe (the process handling the TLS-wrapped KVM/virtual-media channel)
and uses RunAsDate's "Attach To Process" feature to fake its clock, so the
expired default vendor TLS certificate validates again.

Does NOT touch the real system clock.
#>
param(
    [string]$FakeDate = '01\04\2026',
    [string]$FakeTime = '12:00:00',
    [string]$ProcessMatch = 'stunnel'
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$toolsDir = Join-Path $root 'tools'
$runAsDatePath = Join-Path $toolsDir 'RunAsDate.exe'
$expectedSha256 = '2361DD3272C2CA4046B3733CF464FC2B285A5B9D68B03EC8D43D874F4CE8276'

if (-not (Test-Path $runAsDatePath)) {
    Write-Host 'RunAsDate.exe not found locally, downloading from nirsoft.net ...'
    New-Item -ItemType Directory -Force -Path $toolsDir | Out-Null
    $zipPath = Join-Path $toolsDir 'runasdate.zip'
    Invoke-WebRequest -Uri 'https://www.nirsoft.net/utils/runasdate.zip' -OutFile $zipPath -UseBasicParsing
    Expand-Archive -Path $zipPath -DestinationPath $toolsDir -Force
    Remove-Item $zipPath -Force
}

$actualHash = (Get-FileHash -Path $runAsDatePath -Algorithm SHA256).Hash
if ($actualHash -ne $expectedSha256) {
    Write-Warning "RunAsDate.exe hash mismatch! Expected $expectedSha256, got $actualHash."
    Write-Warning 'Refusing to run an unverified binary. Delete tools\RunAsDate.exe and re-run to retry the download, or place a verified copy there yourself.'
    exit 1
}

$pidFile = Join-Path $root 'watcher.pid'
$logFile = Join-Path $root 'watcher.log'

if (Test-Path $pidFile) {
    $oldPid = Get-Content $pidFile
    if ($oldPid -and (Get-Process -Id $oldPid -ErrorAction SilentlyContinue)) {
        Write-Host "Watcher already running (PID $oldPid). Run Stop-IkvmCertFix.ps1 first if you want to restart it."
        exit 0
    }
}

$watcherScript = Join-Path $root 'Watcher.ps1'
$argList = @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden',
    '-File', "`"$watcherScript`"",
    '-RunAsDate', "`"$runAsDatePath`"",
    '-FakeDate', "`"$FakeDate`"",
    '-FakeTime', "`"$FakeTime`"",
    '-ProcessMatch', "`"$ProcessMatch`"",
    '-LogFile', "`"$logFile`""
) -join ' '

$proc = Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -WindowStyle Hidden -PassThru
$proc.Id | Set-Content -Path $pidFile

Write-Host "Watcher started (PID $($proc.Id))."
Write-Host "Log file: $logFile"
Write-Host 'Now launch the iKVM / virtual media Java client as usual.'
Write-Host 'To stop: .\Stop-IkvmCertFix.ps1'
