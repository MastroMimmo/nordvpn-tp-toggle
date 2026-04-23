# Toggle-NordTP.ps1
# Pauses or resumes NordVPN Threat Protection service on demand.
# Useful when Threat Protection hammers CPU during large archive extractions,
# big file transfers, or heavy disk I/O and causes near-zero throughput.
#
# Usage: double-click Toggle-NordTP.bat (recommended) or right-click this file -> Run with PowerShell
# Auto-elevates via UAC if not already admin.

$ErrorActionPreference = "Stop"

# ---- Self-elevate if not admin ----
$principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Start-Process powershell -Verb RunAs -ArgumentList "-NoProfile","-ExecutionPolicy","Bypass","-File",$PSCommandPath
    exit
}

# ---- Candidate service names (futureproof across NordVPN versions) ----
$candidates = @(
    "nordsec-threatprotection-service",
    "NordSecThreatProtection",
    "NordVpnThreatProtection"
)

$svc = $null
foreach ($name in $candidates) {
    $s = Get-Service -Name $name -ErrorAction SilentlyContinue
    if ($s) { $svc = $s; break }
}

function Write-Banner($text, $color) {
    $line = "=" * 60
    Write-Host ""
    Write-Host $line -ForegroundColor $color
    Write-Host "  $text" -ForegroundColor $color
    Write-Host $line -ForegroundColor $color
    Write-Host ""
}

if (-not $svc) {
    Write-Banner "NordVPN Threat Protection service NOT FOUND" "Red"
    Write-Host "Checked names:" -ForegroundColor Yellow
    $candidates | ForEach-Object { Write-Host "  - $_" }
    Write-Host ""
    Write-Host "Possible reasons:" -ForegroundColor Yellow
    Write-Host "  * NordVPN not installed"
    Write-Host "  * Threat Protection feature disabled in NordVPN app"
    Write-Host "  * NordVPN version older than Threat Protection release (~2022)"
    Write-Host "  * Service renamed in newer NordVPN version"
    Write-Host ""
    Write-Host "Check installed Nord services manually:" -ForegroundColor Cyan
    Write-Host '  Get-Service | Where-Object { $_.Name -match "nord|threat" }'
    Start-Sleep -Seconds 10
    exit 1
}

$svcName = $svc.Name

# ---- Toggle logic ----
if ($svc.Status -eq "Running") {
    Write-Banner "PAUSING NordVPN Threat Protection" "Yellow"

    # Kill recovery policy so it does NOT auto-restart after stop
    sc.exe failure $svcName reset= 0 actions= "////" | Out-Null
    # Disable auto-start at boot
    sc.exe config  $svcName start= disabled | Out-Null

    try { Stop-Service -Name $svcName -Force -ErrorAction Stop } catch { }

    # Kill process if still alive (belt & suspenders)
    Get-Process -Name $svcName -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

    Start-Sleep -Seconds 2
    $final = Get-Service -Name $svcName
    if ($final.Status -eq "Stopped") {
        Write-Banner "PAUSED - extract / transfer in peace" "Green"
    } else {
        Write-Banner "Stop failed - current status: $($final.Status)" "Red"
    }

} else {
    Write-Banner "RESTORING NordVPN Threat Protection" "Yellow"

    # Restore normal auto-start
    sc.exe config  $svcName start= auto | Out-Null
    # Restore default recovery: restart on failure (60s delays, reset counter after 1 day)
    sc.exe failure $svcName reset= 86400 actions= restart/60000/restart/60000/restart/60000 | Out-Null

    try { Start-Service -Name $svcName -ErrorAction Stop } catch { }

    Start-Sleep -Seconds 2
    $final = Get-Service -Name $svcName
    if ($final.Status -eq "Running") {
        Write-Banner "RESTORED - Threat Protection active" "Green"
    } else {
        Write-Banner "Start failed - current status: $($final.Status)" "Red"
    }
}

# ---- Final state ----
Write-Host "Final state:" -ForegroundColor Cyan
Get-Service -Name $svcName | Format-List Name, DisplayName, Status, StartType

Write-Host "Window closes in 5 seconds..." -ForegroundColor DarkGray
Start-Sleep -Seconds 5
