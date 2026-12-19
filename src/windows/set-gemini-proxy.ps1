# Enable the Gemini desktop app's native Windows system proxy resolver (no TUN mode, no shortcut flags).
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File src/windows/set-gemini-proxy.ps1
# Close Gemini completely (including system tray) before running, then relaunch.

param(
    [string]$ConfigDir = "$env:LOCALAPPDATA\Google\Gemini\Config"
)

if (-not (Test-Path $ConfigDir)) {
    New-Item -ItemType Directory -Path $ConfigDir -Force | Out-Null
}

$prefsPath = Join-Path $ConfigDir "sys_preferences.json"
$prefs = [ordered]@{}

if (Test-Path $prefsPath) {
    $existing = Get-Content $prefsPath -Raw | ConvertFrom-Json
    foreach ($p in $existing.PSObject.Properties) {
        $prefs[$p.Name] = $p.Value
    }
}

$prefs["EnableProxyResolver"] = $true
$json = ($prefs | ConvertTo-Json -Depth 10) + "`n"
[System.IO.File]::WriteAllText($prefsPath, $json, (New-Object System.Text.UTF8Encoding($false)))

Write-Output "Updated $prefsPath"
Get-Content $prefsPath -Raw
