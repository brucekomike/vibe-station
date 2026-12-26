<#
.SYNOPSIS
    Audit and update compiling dependencies on a Windows self-hosted CI runner host.

.DESCRIPTION
    Checks installed versions against the pinned baseline (Qt 6.8.3 msvc2022_64,
    OpenSSL 3, VS 2022 Build Tools, CMake, Ninja, PowerShell 7, Inno Setup 6),
    warns about OpenSSL 4 / VS 2026 coexistence traps, optionally upgrades WinGet
    packages and aqtinstall, refreshes C:\ci\tools\ninja.exe, and prints the
    current runner .env snippet.

.PARAMETER QtVersion
    Expected pinned Qt version (default: 6.8.3).

.PARAMETER QtRoot
    Base directory for Qt and Qt Tools (default: C:\Qt).

.PARAMETER ToolsDir
    Machine-wide directory for portable CI tools such as ninja.exe (default: C:\ci\tools).

.PARAMETER CheckOnly
    Report installed versions and warnings without upgrading anything.

.PARAMETER ParallelLevel
    Value to emit for CMAKE_BUILD_PARALLEL_LEVEL in the .env snippet (default: 8).

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\src\windows\update-windows-ci-deps.ps1 -CheckOnly

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\src\windows\update-windows-ci-deps.ps1
#>
[CmdletBinding()]
param(
    [string]$QtVersion = '6.8.3',
    [string]$QtRoot = 'C:\Qt',
    [string]$ToolsDir = 'C:\ci\tools',
    [switch]$CheckOnly,
    [int]$ParallelLevel = 8
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Step {
    param([string]$Message)
    Write-Host "`n==> $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Label, [string]$Value)
    Write-Host ("    [OK]   {0,-28} {1}" -f $Label, $Value) -ForegroundColor Green
}

function Write-Missing {
    param([string]$Label, [string]$Detail)
    Write-Host ("    [MISS] {0,-28} {1}" -f $Label, $Detail) -ForegroundColor Red
}

function Write-WarnLine {
    param([string]$Message)
    Write-Host "    [WARN] $Message" -ForegroundColor Yellow
}

function Get-PythonExe {
    foreach ($candidate in @('python', 'py')) {
        $cmd = Get-Command $candidate -ErrorAction SilentlyContinue
        if ($cmd -and $cmd.Source -notmatch 'WindowsApps') {
            return $cmd.Source
        }
    }
    $common = Get-ChildItem 'C:\Program Files\Python*\python.exe' -ErrorAction SilentlyContinue |
              Sort-Object FullName -Descending | Select-Object -First 1
    if ($common) { return $common.FullName }
    return $null
}

function Update-WingetPackage {
    param([string]$PackageId, [string]$DisplayName)
    if ($CheckOnly) { return }
    Write-Host "    Updating $DisplayName ($PackageId)..."
    & winget upgrade --id $PackageId --exact --source winget --accept-package-agreements --accept-source-agreements
    # winget returns 0 on success and -1978335189 (0x8A15002B) when already up to date
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) {
        Write-WarnLine "winget upgrade for $PackageId exited with code $LASTEXITCODE (may already be current or require elevation)."
    }
}

# ---------------------------------------------------------------------------
# 1. Optional upgrades
# ---------------------------------------------------------------------------
if (-not $CheckOnly) {
    Write-Step "Upgrading WinGet CI packages (does NOT upgrade Qt major/minor pin)"
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Update-WingetPackage -PackageId 'Microsoft.PowerShell' -DisplayName 'PowerShell 7'
        Update-WingetPackage -PackageId 'Git.Git' -DisplayName 'Git for Windows'
        Update-WingetPackage -PackageId 'Kitware.CMake' -DisplayName 'CMake'
        Update-WingetPackage -PackageId 'Ninja-build.Ninja' -DisplayName 'Ninja'
        Update-WingetPackage -PackageId 'JRSoftware.InnoSetup' -DisplayName 'Inno Setup 6'
        Update-WingetPackage -PackageId 'Python.Python.3.12' -DisplayName 'Python 3.12'
        Update-WingetPackage -PackageId 'Microsoft.VisualStudio.2022.BuildTools' -DisplayName 'VS 2022 Build Tools'
    } else {
        Write-WarnLine "winget not found; skipping WinGet upgrades."
    }

    # Refresh machine-wide ninja.exe copy if WinGet updated it
    $wingetNinja = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter 'ninja.exe' -Recurse -ErrorAction SilentlyContinue |
                   Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($wingetNinja) {
        $targetNinja = Join-Path $ToolsDir 'ninja.exe'
        New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null
        Copy-Item -Path $wingetNinja.FullName -Destination $targetNinja -Force
        Write-Host "    Refreshed $targetNinja from $($wingetNinja.FullName)"
    }

    $pythonForUpgrade = Get-PythonExe
    if ($pythonForUpgrade) {
        Write-Host "    Upgrading aqtinstall..."
        & $pythonForUpgrade -m pip install --upgrade aqtinstall
        if ($LASTEXITCODE -ne 0) {
            Write-WarnLine "pip upgrade for aqtinstall exited with code $LASTEXITCODE"
        }
    }
}

# ---------------------------------------------------------------------------
# 2. Version & baseline audit
# ---------------------------------------------------------------------------
Write-Step "Installed toolchain audit (pinned Qt: $QtVersion)"

# PowerShell 7
$pwshCmd = Get-Command pwsh -ErrorAction SilentlyContinue
if (-not $pwshCmd -and (Test-Path 'C:\Program Files\PowerShell\7\pwsh.exe')) {
    $pwshExe = 'C:\Program Files\PowerShell\7\pwsh.exe'
} elseif ($pwshCmd) {
    $pwshExe = $pwshCmd.Source
} else {
    $pwshExe = $null
}
if ($pwshExe) {
    $pwshVer = (& $pwshExe --version 2>$null).Trim()
    Write-Ok 'PowerShell 7 (pwsh)' "$pwshVer ($pwshExe)"
} else {
    Write-Missing 'PowerShell 7 (pwsh)' 'Not installed (required by kore/release.yml & gitlab-runner pwsh executor)'
}

# Git
$gitCmd = Get-Command git -ErrorAction SilentlyContinue
if ($gitCmd) {
    Write-Ok 'Git' ((& $gitCmd.Source --version 2>$null).Trim())
} else {
    Write-Missing 'Git' 'Not found on PATH'
}

# CMake
$cmakeCmd = Get-Command cmake -ErrorAction SilentlyContinue
if ($cmakeCmd) {
    $cmakeLine = (& $cmakeCmd.Source --version 2>$null | Select-Object -First 1).Trim()
    Write-Ok 'CMake' "$cmakeLine ($($cmakeCmd.Source))"
} else {
    Write-Missing 'CMake' 'Not found on PATH'
}

# Ninja (check machine-wide first)
$machineNinja = Join-Path $ToolsDir 'ninja.exe'
$ninjaCmd = Get-Command ninja -ErrorAction SilentlyContinue
if (Test-Path $machineNinja) {
    Write-Ok 'Ninja (machine-wide)' "$(& $machineNinja --version 2>$null) ($machineNinja)"
} elseif ($ninjaCmd) {
    Write-Ok 'Ninja (user PATH only)' "$(& $ninjaCmd.Source --version 2>$null) ($($ninjaCmd.Source))"
    Write-WarnLine "Ninja is NOT at $machineNinja; a low-privilege CI service account may fail to find it."
} else {
    Write-Missing 'Ninja' "Not found at $machineNinja or on PATH"
}

# VS 2022 Build Tools vs VS 2026
$vswhere = 'C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe'
$vs2022Path = $null
if (Test-Path $vswhere) {
    $vs2022Path = (& $vswhere -products Microsoft.VisualStudio.Product.BuildTools -version '[17.0,18.0)' -property installationPath 2>$null | Select-Object -First 1)
    $vs2022Ver = (& $vswhere -products Microsoft.VisualStudio.Product.BuildTools -version '[17.0,18.0)' -property installationVersion 2>$null | Select-Object -First 1)
    if ($vs2022Path) {
        Write-Ok 'VS 2022 Build Tools' "$vs2022Ver ($vs2022Path)"
    } else {
        Write-Missing 'VS 2022 Build Tools' 'Not installed'
    }
    $vs18Path = (& $vswhere -all -products * -version '[18.0,19.0)' -property installationPath 2>$null | Select-Object -First 1)
    $vs18Ver = (& $vswhere -all -products * -version '[18.0,19.0)' -property installationVersion 2>$null | Select-Object -First 1)
    if ($vs18Path) {
        Write-WarnLine "VS 2026 ($vs18Ver) also installed at '$vs18Path'. Always call VS 2022 vcvars64.bat explicitly in CI."
    }
} else {
    Write-Missing 'vswhere.exe' 'Visual Studio Installer not found'
}

# Qt 6.8.3 msvc2022_64
$qtArchDir = Join-Path $QtRoot "$QtVersion\msvc2022_64"
$qtConfig = Join-Path $qtArchDir 'lib\cmake\Qt6\Qt6Config.cmake'
if (Test-Path $qtConfig) {
    Write-Ok "Qt $QtVersion msvc2022_64" $qtArchDir
} else {
    Write-Missing "Qt $QtVersion msvc2022_64" "Missing $qtConfig"
}

# OpenSSL 3 vs OpenSSL 4 trap
$openssl3Dir = Join-Path $QtRoot 'Tools\OpenSSLv3\Win_x64'
$openssl3Dll = Join-Path $openssl3Dir 'bin\libcrypto-3-x64.dll'
if (Test-Path $openssl3Dll) {
    Write-Ok 'OpenSSL 3 (x64)' $openssl3Dir
} else {
    Write-Missing 'OpenSSL 3 (x64)' "Missing $openssl3Dll"
}
if (Test-Path 'C:\Program Files\OpenSSL-Win64\libcrypto-4-x64.dll') {
    Write-WarnLine "OpenSSL 4 (libcrypto-4-x64.dll) exists at 'C:\Program Files\OpenSSL-Win64'. Never let CMake pick it up for Qt 6.8.3 builds."
}

# Inno Setup 6
$isccExe = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
if (Test-Path $isccExe) {
    $isccInfo = (Get-Item $isccExe).VersionInfo
    $isccVer = if ($isccInfo.FileVersion) { $isccInfo.FileVersion } else { 'installed' }
    Write-Ok 'Inno Setup 6' "$isccVer ($isccExe)"
} else {
    Write-Missing 'Inno Setup 6' "Missing $isccExe"
}

# Python + aqtinstall
$pythonExe = Get-PythonExe
if ($pythonExe) {
    $pyVer = (& $pythonExe --version 2>&1 | Out-String).Trim()
    $aqtVer = $null
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $aqtOut = & $pythonExe -m aqt version 2>&1
        if ($LASTEXITCODE -eq 0) { $aqtVer = ($aqtOut | Out-String).Trim() }
    } finally {
        $ErrorActionPreference = $prevEap
    }
    if ($aqtVer) {
        Write-Ok 'Python / aqtinstall' "$pyVer / aqt $aqtVer"
    } else {
        Write-Ok 'Python' "$pyVer ($pythonExe)"
        Write-Missing 'aqtinstall' "Run: $pythonExe -m pip install --upgrade aqtinstall"
    }
} else {
    Write-Missing 'Python 3.12' 'Not found'
}

# ---------------------------------------------------------------------------
# 3. Runner .env snippet
# ---------------------------------------------------------------------------
Write-Step "Recommended runner .env snippet"
$vs2022Resolved = if ($vs2022Path) { $vs2022Path.Trim() } else { 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools' }
$vcvars64 = Join-Path $vs2022Resolved 'VC\Auxiliary\Build\vcvars64.bat'
$cmakeDir = 'C:\Program Files\CMake\bin'
$pwshDir = 'C:\Program Files\PowerShell\7'

@"
QT_ROOT=$qtArchDir
Qt6_DIR=$qtArchDir\lib\cmake\Qt6
CMAKE_PREFIX_PATH=$qtArchDir;$openssl3Dir
OPENSSL_ROOT_DIR=$openssl3Dir
INNO_SETUP_ISCC=$isccExe
VS2022_VCVARS=$vcvars64
NINJA_EXE=$machineNinja
CMAKE_BUILD_PARALLEL_LEVEL=$ParallelLevel
PATH=$ToolsDir;$cmakeDir;$pwshDir;C:\Program Files\Git\cmd;C:\windows\system32;C:\windows;C:\windows\System32\Wbem;C:\windows\System32\WindowsPowerShell\v1.0\
"@ | Write-Host

if ($CheckOnly) {
    Write-Host "`nCheckOnly complete. No packages were modified." -ForegroundColor Cyan
} else {
    Write-Host "`nUpdate complete. Restart GitHub/GitLab runner services only if PATH or .env changed." -ForegroundColor Green
}
