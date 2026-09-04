param(
    [Parameter(Mandatory = $true)][string]$RunAsDate,
    [Parameter(Mandatory = $true)][string]$FakeDate,
    [Parameter(Mandatory = $true)][string]$FakeTime,
    [Parameter(Mandatory = $true)][string]$ProcessMatch,
    [Parameter(Mandatory = $true)][string]$LogFile
)

$seen = @{}
$i = 0
"[$(Get-Date -Format o)] watcher started, pid=$PID, match='$ProcessMatch', fakeDate=$FakeDate $FakeTime" | Add-Content -Path $LogFile

while ($true) {
    $i++
    try {
        $allProcs = Get-CimInstance Win32_Process -ErrorAction Stop
    } catch {
        "[$(Get-Date -Format o)] enumeration ERROR: $_" | Add-Content -Path $LogFile
        $allProcs = @()
    }

    $candidates = @()
    $byTitle = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowTitle -like "*$ProcessMatch*" }
    foreach ($p in $byTitle) { $candidates += $p.Id }
    foreach ($p in ($allProcs | Where-Object { ($_.CommandLine -and $_.CommandLine -like "*$ProcessMatch*") -or ($_.Name -like "*$ProcessMatch*") })) {
        $candidates += [int]$p.ProcessId
    }
    $candidates = $candidates | Select-Object -Unique

    foreach ($cpid in $candidates) {
        if (-not $seen.ContainsKey($cpid)) {
            $seen[$cpid] = $true
            $info = $allProcs | Where-Object { $_.ProcessId -eq $cpid }
            "[$(Get-Date -Format o)] NEW candidate pid=$cpid Name=$($info.Name) Path=$($info.ExecutablePath)" | Add-Content -Path $LogFile
            $res = & $RunAsDate $FakeDate $FakeTime "Attach:$cpid" 2>&1
            "[$(Get-Date -Format o)] attach pid=$cpid exitcode=$LASTEXITCODE output=$res" | Add-Content -Path $LogFile
        }
    }

    if ($i % 200 -eq 0) {
        "[$(Get-Date -Format o)] heartbeat, poll #$i, seen pids=$($seen.Keys -join ',')" | Add-Content -Path $LogFile
    }
    Start-Sleep -Milliseconds 50
}
