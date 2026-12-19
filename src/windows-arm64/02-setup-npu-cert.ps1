<#
.SYNOPSIS
    Enable Windows test-signing and create/install the self-signed GGML.HTP.v1 certificate for Hexagon NPU ops.
#>
[CmdletBinding()]
param(
    [string]$CertDir = "$env:USERPROFILE\Certs",
    [string]$WindowsSdkBin = ""
)

$ErrorActionPreference = "Stop"

# 1. Check / enable TESTSIGNING
$bcd = bcdedit /enum "{current}" | Out-String
if ($bcd -notmatch "testsigning\s+Yes") {
    Write-Host "Enabling TESTSIGNING..."
    bcdedit /set TESTSIGNING ON
    Write-Warning "TESTSIGNING enabled. A REBOOT is required before Windows will load self-signed HTP NPU libraries."
} else {
    Write-Host "TESTSIGNING is already enabled."
}

# 2. Locate Windows SDK bin (makecert, pvk2pfx, signtool)
if ([string]::IsNullOrWhiteSpace($WindowsSdkBin)) {
    $sdkRoot = "C:\Program Files (x86)\Windows Kits\10\bin"
    $candidates = Get-ChildItem -Path $sdkRoot -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -match "^\d+\.\d+\.\d+\.\d+$" } |
        Sort-Object Name -Descending
    foreach ($dir in $candidates) {
        $arm64Bin = Join-Path $dir.FullName "arm64"
        $x64Bin   = Join-Path $dir.FullName "x64"
        if (Test-Path (Join-Path $arm64Bin "signtool.exe")) {
            $WindowsSdkBin = $arm64Bin
            break
        } elseif (Test-Path (Join-Path $x64Bin "signtool.exe")) {
            $WindowsSdkBin = $x64Bin
            break
        }
    }
}

if ([string]::IsNullOrWhiteSpace($WindowsSdkBin) -or -not (Test-Path $WindowsSdkBin)) {
    throw "Windows SDK bin directory not found. Install Windows 10/11 SDK + WDK via Visual Studio Installer."
}
Write-Host "Using Windows SDK bin: $WindowsSdkBin"

New-Item -ItemType Directory -Force -Path $CertDir | Out-Null
$pvk = Join-Path $CertDir "ggml-htp-v1.pvk"
$cer = Join-Path $CertDir "ggml-htp-v1.cer"
$pfx = Join-Path $CertDir "ggml-htp-v1.pfx"

if (-not (Test-Path $pfx)) {
    $makecert = Join-Path $WindowsSdkBin "makecert.exe"
    $pvk2pfx  = Join-Path $WindowsSdkBin "pvk2pfx.exe"
    Write-Host "Creating self-signed certificate GGML.HTP.v1..."
    & $makecert -r -pe -ss PrivateCertStore -n "CN=GGML.HTP.v1" -eku "1.3.6.1.5.5.7.3.3" -sv $pvk $cer
    & $pvk2pfx -pvk $pvk -spc $cer -pfx $pfx
} else {
    Write-Host "Certificate already exists: $pfx"
}

Write-Host "Importing certificate into LocalMachine\Root and LocalMachine\TrustedPublisher..."
Import-PfxCertificate -FilePath $pfx -CertStoreLocation "Cert:\LocalMachine\Root" | Out-Null
Import-PfxCertificate -FilePath $pfx -CertStoreLocation "Cert:\LocalMachine\TrustedPublisher" | Out-Null

Write-Host "Done. Certificate path: $pfx"
