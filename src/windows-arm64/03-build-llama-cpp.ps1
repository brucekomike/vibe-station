<#
.SYNOPSIS
    Build llama.cpp for Windows ARM64 with Qualcomm Hexagon NPU + CPU (+ OpenCL) backends.
#>
[CmdletBinding()]
param(
    [string]$SourceDir = "C:\llama-cpp-src",
    [string]$InstallDir = "C:\llama-cpp-wos",
    [string]$CertPath = "$env:USERPROFILE\Certs\ggml-htp-v1.pfx",
    [switch]$CpuOnlyFallback
)

$ErrorActionPreference = "Stop"

if ($CpuOnlyFallback) {
    Write-Host "Downloading latest prebuilt llama.cpp Windows ARM64 CPU release..."
    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/ggml-org/llama.cpp/releases/latest"
    $asset = $rel.assets | Where-Object { $_.name -match "bin-win-cpu-arm64\.zip$" } | Select-Object -First 1
    if ($null -eq $asset) {
        $rels = Invoke-RestMethod -Uri "https://api.github.com/repos/ggml-org/llama.cpp/releases?per_page=5"
        foreach ($r in $rels) {
            $asset = $r.assets | Where-Object { $_.name -match "bin-win-cpu-arm64\.zip$" } | Select-Object -First 1
            if ($null -ne $asset) { break }
        }
    }
    if ($null -eq $asset) { throw "Could not find bin-win-cpu-arm64.zip in recent llama.cpp releases." }
    $zipPath = Join-Path $env:TEMP $asset.name
    curl.exe -L -o $zipPath $asset.browser_download_url
    New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
    Expand-Archive -Path $zipPath -DestinationPath $InstallDir -Force
    Write-Host "Installed CPU-only fallback binaries to $InstallDir"
    exit 0
}

if (-not (Test-Path $SourceDir)) {
    throw "Source directory $SourceDir not found. Run 01-setup-toolchain.ps1 first."
}
if (-not (Test-Path $CertPath)) {
    throw "HTP signing certificate $CertPath not found. Run 02-setup-npu-cert.ps1 first."
}

# Locate Qualcomm SDKs
$openclSdk = Get-ChildItem "C:\Qualcomm\OpenCL_SDK" -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
$hexSdk    = Get-ChildItem "C:\Qualcomm\Hexagon_SDK" -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
if ($null -eq $hexSdk) { throw "Hexagon SDK not found under C:\Qualcomm\Hexagon_SDK. Run 01-setup-toolchain.ps1." }

$hexTools = Get-ChildItem (Join-Path $hexSdk.FullName "tools\HEXAGON_Tools") -Directory | Sort-Object Name -Descending | Select-Object -First 1
$winSdk   = Get-ChildItem "C:\Program Files (x86)\Windows Kits\10\bin" -Directory | Where-Object { $_.Name -match "^\d+\.\d+\.\d+\.\d+$" } | Sort-Object Name -Descending | Select-Object -First 1

if ($null -ne $openclSdk) { $env:OPENCL_SDK_ROOT = $openclSdk.FullName }
$env:HEXAGON_SDK_ROOT   = $hexSdk.FullName
$env:HEXAGON_TOOLS_ROOT = $hexTools.FullName
$env:HEXAGON_HTP_CERT   = $CertPath
$env:WINDOWS_SDK_BIN    = $winSdk.FullName

Write-Host "HEXAGON_SDK_ROOT   = $env:HEXAGON_SDK_ROOT"
Write-Host "HEXAGON_TOOLS_ROOT = $env:HEXAGON_TOOLS_ROOT"
Write-Host "OPENCL_SDK_ROOT    = $env:OPENCL_SDK_ROOT"
Write-Host "HEXAGON_HTP_CERT   = $env:HEXAGON_HTP_CERT"
Write-Host "WINDOWS_SDK_BIN    = $env:WINDOWS_SDK_BIN"

# Refresh PATH and ensure LLVM\bin is present
$env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")
if (Test-Path "C:\Program Files\LLVM\bin") {
    $env:PATH = "C:\Program Files\LLVM\bin;$env:PATH"
}

# Load Visual Studio Developer environment (MSVC ARM64 + UCRT) if available
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path $vswhere) {
    $vsPath = & $vswhere -latest -products * -property installationPath | Select-Object -First 1
    if ($vsPath) {
        $vsDevCmd = Join-Path $vsPath "Common7\Tools\VsDevCmd.bat"
        if (Test-Path $vsDevCmd) {
            Write-Host "Loading VS Dev environment from $vsDevCmd (arm64)..."
            $cmdOut = cmd.exe /c "`"$vsDevCmd`" -arch=arm64 -host_arch=arm64 -no_logo >nul && set"
            foreach ($line in $cmdOut) {
                if ($line -match "^([^=]+)=(.*)$") {
                    [System.Environment]::SetEnvironmentVariable($matches[1], $matches[2], "Process")
                }
            }
            if (Test-Path "C:\Program Files\LLVM\bin") {
                $env:PATH = "C:\Program Files\LLVM\bin;$env:PATH"
            }
        }
    }
}

Push-Location $SourceDir
try {
    Copy-Item -Force "docs\backend\snapdragon\CMakeUserPresets.json" "CMakeUserPresets.json"
    $buildDir = Join-Path $SourceDir "build-wos"
    cmake --preset arm64-windows-snapdragon-release -B $buildDir -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_TESTS=OFF
    if ($LASTEXITCODE -ne 0) { throw "CMake configure failed with exit code $LASTEXITCODE" }
    cmake --build $buildDir --config Release -j
    if ($LASTEXITCODE -ne 0) { throw "CMake build failed with exit code $LASTEXITCODE" }
    cmake --install $buildDir --prefix $InstallDir
    if ($LASTEXITCODE -ne 0) { throw "CMake install failed with exit code $LASTEXITCODE" }

    $catFile = Join-Path $InstallDir "lib\libggml-htp.cat"
    if (Test-Path $catFile) {
        $signtool = Join-Path $env:WINDOWS_SDK_BIN "arm64\signtool.exe"
        if (-not (Test-Path $signtool)) { $signtool = Join-Path $env:WINDOWS_SDK_BIN "x64\signtool.exe" }
        & $signtool verify /v /pa $catFile
        if ($LASTEXITCODE -ne 0) { throw "signtool verify failed with exit code $LASTEXITCODE" }
    }
} finally {
    Pop-Location
}

Write-Host "`nBuild & install complete: $InstallDir"
