<#
.SYNOPSIS
    Check which service/process is currently using the Hexagon NPU and disable it.
#>
[CmdletBinding()]
param(
    [switch]$ReEnable
)

$ErrorActionPreference = "Stop"

if ($ReEnable) {
    Write-Host "Re-enabling WSAIFabricSvc..."
    Set-Service -Name "WSAIFabricSvc" -StartupType Automatic
    Start-Service -Name "WSAIFabricSvc"
    Get-Service -Name "WSAIFabricSvc" | Select-Object Name, Status, StartType
    exit 0
}

Write-Host "=== Current NPU / Compute Engine Usage ==="
$samples = (Get-Counter "\GPU Engine(*)\Utilization Percentage" -ErrorAction SilentlyContinue).CounterSamples
$samples | Where-Object { $_.CookedValue -gt 0 -and $_.InstanceName -match "engtype_compute" } | ForEach-Object {
    if ($_.InstanceName -match "pid_(\d+)") {
        $procId = [int]$matches[1]
        $pname = (Get-Process -Id $procId -ErrorAction SilentlyContinue).ProcessName
        Write-Host ("  {0} (PID {1}): {2} = {3:N2}%" -f $pname, $procId, $_.InstanceName, $_.CookedValue)
    }
}

Write-Host "`n=== Stopping & Disabling WSAIFabricSvc (Windows AI Fabric / WorkloadsSessionHost) ==="
$svc = Get-Service -Name "WSAIFabricSvc" -ErrorAction SilentlyContinue
if ($null -eq $svc) {
    Write-Host "WSAIFabricSvc not found."
    exit 0
}

if ($svc.Status -ne "Stopped") {
    Stop-Service -Name "WSAIFabricSvc" -Force
}
Set-Service -Name "WSAIFabricSvc" -StartupType Disabled

Get-Process -Name "WorkloadsSessionHost" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

Get-Service -Name "WSAIFabricSvc" | Select-Object Name, DisplayName, Status, StartType | Format-Table -AutoSize
