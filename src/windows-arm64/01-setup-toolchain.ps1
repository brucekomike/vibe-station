<#
.SYNOPSIS
    Install toolchain dependencies, clone ggml-org/llama.cpp, and install Hexagon + OpenCL SDKs.
#>
[CmdletBinding()]
param(
    [string]$WorkDir = "C:\llama-cpp-src"
)

$ErrorActionPreference = "Stop"

$wingetPackages = @(
    "Git.Git",
    "Kitware.CMake",
    "Ninja-build.Ninja",
    "LLVM.LLVM",
    "Python.Python.3.12",
    "Microsoft.WindowsWDK.10.0.26100"
)

foreach ($pkg in $wingetPackages) {
    Write-Host "Checking/installing $pkg via winget..."
    winget install --id $pkg --exact --accept-source-agreements --accept-package-agreements --silent | Out-Null
}

# Refresh PATH in current session
$env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")

if (-not (Test-Path $WorkDir)) {
    Write-Host "Cloning ggml-org/llama.cpp into $WorkDir..."
    git clone --depth 1 https://github.com/ggml-org/llama.cpp.git $WorkDir
} else {
    Write-Host "Updating existing repo in $WorkDir..."
    git -C $WorkDir pull --ff-only
}

Push-Location $WorkDir
try {
    Write-Host "Installing Qualcomm Hexagon & OpenCL SDKs under C:\Qualcomm..."
    python scripts\snapdragon\setup-sdk.py --hexagon --opencl
} finally {
    Pop-Location
}

Write-Host "`nToolchain & SDK setup complete."
Write-Host "Ensure Visual Studio 2026 (or Build Tools) with MSVC ARM64 + Windows SDK/WDK is installed before building."
