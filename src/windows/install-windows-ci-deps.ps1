<#
.SYNOPSIS
    Install and verify compiling dependencies for a dedicated Windows self-hosted CI runner.

.DESCRIPTION
    Idempotent setup script for a Windows x64 CI runner host targeting:
      - Qt 6.8.3 (msvc2022_64)
      - OpenSSL 3 (win64_x64) installed under C:\Qt\Tools\OpenSSLv3\Win_x64
      - Visual Studio 2022 Build Tools (Desktop development with C++)
      - CMake (system-wide)
      - Ninja (machine-wide under C:\ci\tools so service accounts can execute it)
      - PowerShell 7 (pwsh, required by workflows using `shell: pwsh` and gitlab-runner)
      - Inno Setup 6
      - Python 3.12 + aqtinstall

    Intentionally does NOT add Qt, OpenSSL, or VS 2022 to the global Machine/User PATH
    so interactive desktop environments (e.g. VS 2026, OpenSSL 4) stay clean.

.PARAMETER QtVersion
    Qt version to install via aqtinstall (default: 6.8.3).

.PARAMETER QtRoot
    Base directory for Qt and Qt Tools (default: C:\Qt).

.PARAMETER ToolsDir
    Machine-wide directory for portable CI tools such as ninja.exe (default: C:\ci\tools).

.PARAMETER DryRun
    Print planned actions without installing or modifying anything.

.PARAMETER SkipQt
    Skip installing Qt 6.8.3 via aqtinstall.

.PARAMETER SkipOpenSsl
    Skip installing OpenSSL 3 (win64_x64) via aqtinstall.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\src\windows\install-windows-ci-deps.ps1 -DryRun

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\src\windows\install-windows-ci-deps.ps1
#>
[CmdletBinding()]
param(
    [string]$QtVersion = '6.8.3',
    [string]$QtRoot = 'C:\Qt',
    [string]$ToolsDir = 'C:\ci\tools',
    [switch]$DryRun,
    [switch]$SkipQt,
    [switch]$SkipOpenSsl
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Write-Step {
    param([string]$Message)
    Write-Host "`n==> $Message" -ForegroundColor Cyan
}

function Write-Info {
    param([string]$Message)
    Write-Host "    $Message"
}

function Write-WarnLine {
    param([string]$Message)
    Write-Host "    [WARN] $Message" -ForegroundColor Yellow
}

function Invoke-Action {
    param(
        [string]$Description,
        [scriptblock]$Action
    )
    if ($DryRun) {
        Write-Host "    [DRY-RUN] $Description" -ForegroundColor DarkGray
        return
    }
    Write-Info $Description
    & $Action
}

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-WingetPackageInstalled {
    param([string]$PackageId)
    $out = & winget list --id $PackageId --exact --accept-source-agreements 2>$null
    return ($LASTEXITCODE -eq 0 -and ($out -match [regex]::Escape($PackageId)))
}

function Install-WingetPackage {
    param(
        [string]$PackageId,
        [string]$DisplayName,
        [string[]]$ExtraArgs = @()
    )
    if (Test-WingetPackageInstalled -PackageId $PackageId) {
        Write-Info "$DisplayName ($PackageId) already installed."
        return
    }
    $cmdArgs = @('install', '--id', $PackageId, '--exact', '--source', 'winget',
                 '--accept-package-agreements', '--accept-source-agreements') + $ExtraArgs
    Invoke-Action -Description "winget $($cmdArgs -join ' ')" -Action {
        & winget @cmdArgs
        if ($LASTEXITCODE -ne 0) {
            throw "winget install failed for $PackageId (exit code $LASTEXITCODE)"
        }
    }
}

function Get-Vs2022BuildToolsPath {
    $vswhere = 'C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe'
    if (-not (Test-Path $vswhere)) {
        return $null
    }
    $paths = & $vswhere -products Microsoft.VisualStudio.Product.BuildTools -version '[17.0,18.0)' -property installationPath 2>$null
    if ($LASTEXITCODE -ne 0 -or -not $paths) {
        return $null
    }
    return ($paths | Select-Object -First 1).Trim()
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

# ---------------------------------------------------------------------------
# Pre-flight
# ---------------------------------------------------------------------------
Write-Step "Pre-flight checks"
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw "winget is required but was not found on PATH."
}
$isAdmin = Test-IsAdmin
Write-Info "Running as Administrator : $isAdmin"
Write-Info "DryRun                   : $DryRun"
Write-Info "QtVersion / QtRoot       : $QtVersion / $QtRoot"
Write-Info "ToolsDir                 : $ToolsDir"
if (-not $isAdmin -and -not $DryRun) {
    Write-WarnLine "Not elevated; machine-scope installs (VS 2022, pwsh, Inno Setup, C:\ci\tools) may prompt or fail."
}

# ---------------------------------------------------------------------------
# 1. Core CLI & shell tools via winget
# ---------------------------------------------------------------------------
Write-Step "Core CI tools (PowerShell 7, Git, CMake, Inno Setup 6, Python 3.12)"
Install-WingetPackage -PackageId 'Microsoft.PowerShell' -DisplayName 'PowerShell 7' -ExtraArgs @('--scope', 'machine')
Install-WingetPackage -PackageId 'Git.Git' -DisplayName 'Git for Windows' -ExtraArgs @('--scope', 'machine')
Install-WingetPackage -PackageId 'Kitware.CMake' -DisplayName 'CMake' -ExtraArgs @('--scope', 'machine')
Install-WingetPackage -PackageId 'JRSoftware.InnoSetup' -DisplayName 'Inno Setup 6' -ExtraArgs @('--scope', 'machine')
Install-WingetPackage -PackageId 'Python.Python.3.12' -DisplayName 'Python 3.12' -ExtraArgs @('--scope', 'machine')

# ---------------------------------------------------------------------------
# 2. Machine-wide Ninja (avoids user-profile WinGet Links trap for services)
# ---------------------------------------------------------------------------
Write-Step "Ninja (machine-wide under $ToolsDir)"
$targetNinja = Join-Path $ToolsDir 'ninja.exe'
if (Test-Path $targetNinja) {
    $ver = & $targetNinja --version 2>$null
    Write-Info "Already present: $targetNinja (version $ver)"
} else {
    $sourceNinja = $null
    $cmd = Get-Command ninja -ErrorAction SilentlyContinue
    if ($cmd -and (Test-Path $cmd.Source)) {
        $sourceNinja = $cmd.Source
    }
    if (-not $sourceNinja) {
        Install-WingetPackage -PackageId 'Ninja-build.Ninja' -DisplayName 'Ninja'
        $cmd = Get-Command ninja -ErrorAction SilentlyContinue
        if ($cmd -and (Test-Path $cmd.Source)) { $sourceNinja = $cmd.Source }
    }
    Invoke-Action -Description "Copy ninja.exe to $targetNinja for service-account access" -Action {
        New-Item -ItemType Directory -Force -Path $ToolsDir | Out-Null
        if ($sourceNinja) {
            Copy-Item -Path $sourceNinja -Destination $targetNinja -Force
        } else {
            $found = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages" -Filter 'ninja.exe' -Recurse -ErrorAction SilentlyContinue |
                     Select-Object -First 1
            if (-not $found) {
                throw "Could not locate ninja.exe after winget install. Download ninja-win.zip into $ToolsDir manually."
            }
            Copy-Item -Path $found.FullName -Destination $targetNinja -Force
        }
    }
}

# ---------------------------------------------------------------------------
# 3. Visual Studio 2022 Build Tools (Desktop development with C++)
# ---------------------------------------------------------------------------
Write-Step "Visual Studio 2022 Build Tools (msvc2022_64)"
$vs2022Path = Get-Vs2022BuildToolsPath
if ($vs2022Path) {
    Write-Info "Already installed: $vs2022Path"
} else {
    $override = '--quiet --wait --norestart --nocache --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended'
    Install-WingetPackage -PackageId 'Microsoft.VisualStudio.2022.BuildTools' `
        -DisplayName 'VS 2022 Build Tools' `
        -ExtraArgs @('--override', $override)
}

# Check for VS 2026 coexistence warning
$vswhere = 'C:\Program Files (x86)\Microsoft Visual Studio\Installer\vswhere.exe'
if (Test-Path $vswhere) {
    $vs18 = & $vswhere -all -products * -version '[18.0,19.0)' -property installationPath 2>$null
    if ($vs18) {
        Write-WarnLine "VS 2026 detected at '$($vs18 | Select-Object -First 1)'. CI jobs MUST invoke VS 2022 vcvars64.bat explicitly (do not rely on CMake default generator)."
    }
}

# ---------------------------------------------------------------------------
# 4. aqtinstall
# ---------------------------------------------------------------------------
Write-Step "Python aqtinstall"
$pythonExe = Get-PythonExe
if (-not $pythonExe) {
    if ($DryRun) {
        Write-Info "[DRY-RUN] Would install aqtinstall via Python pip once Python 3.12 is installed."
    } else {
        throw "Python executable not found (restart shell after Python install and re-run)."
    }
} else {
    Write-Info "Using Python: $pythonExe"
    $hasAqt = $false
    $aqtVer = $null
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $aqtOut = & $pythonExe -m aqt version 2>&1
        if ($LASTEXITCODE -eq 0) {
            $hasAqt = $true
            $aqtVer = ($aqtOut | Out-String).Trim()
        }
    } finally {
        $ErrorActionPreference = $prevEap
    }
    if ($hasAqt) {
        Write-Info "aqtinstall already installed ($aqtVer)"
    } else {
        Invoke-Action -Description "$pythonExe -m pip install --upgrade aqtinstall" -Action {
            & $pythonExe -m pip install --upgrade aqtinstall
            if ($LASTEXITCODE -ne 0) { throw "Failed to install aqtinstall." }
        }
    }
}

# ---------------------------------------------------------------------------
# 5. Qt 6.8.3 (win64_msvc2022_64)
# ---------------------------------------------------------------------------
$qtArchDir = Join-Path $QtRoot "$QtVersion\msvc2022_64"
Write-Step "Qt $QtVersion (win64_msvc2022_64) -> $qtArchDir"
if ($SkipQt) {
    Write-Info "Skipped (-SkipQt)."
} elseif (Test-Path (Join-Path $qtArchDir 'lib\cmake\Qt6\Qt6Config.cmake')) {
    Write-Info "Already installed: $qtArchDir"
} else {
    Invoke-Action -Description "aqt install-qt windows desktop $QtVersion win64_msvc2022_64 -O $QtRoot" -Action {
        New-Item -ItemType Directory -Force -Path $QtRoot | Out-Null
        & $pythonExe -m aqt install-qt windows desktop $QtVersion win64_msvc2022_64 -O $QtRoot
        if ($LASTEXITCODE -ne 0) { throw "aqt install-qt failed (exit code $LASTEXITCODE)." }
    }
}

# ---------------------------------------------------------------------------
# 6. OpenSSL 3 (x64) via aqtinstall (avoid OpenSSL 4 trap in Program Files)
# ---------------------------------------------------------------------------
$openssl3Dir = Join-Path $QtRoot 'Tools\OpenSSLv3\Win_x64'
Write-Step "OpenSSL 3 (win64_x64) -> $openssl3Dir"
if (Test-Path 'C:\Program Files\OpenSSL-Win64\libcrypto-4-x64.dll') {
    Write-WarnLine "OpenSSL 4 detected in 'C:\Program Files\OpenSSL-Win64'. Pin OPENSSL_ROOT_DIR=$openssl3Dir in runner .env!"
}
if ($SkipOpenSsl) {
    Write-Info "Skipped (-SkipOpenSsl)."
} elseif (Test-Path (Join-Path $openssl3Dir 'bin\libcrypto-3-x64.dll')) {
    Write-Info "Already installed: $openssl3Dir"
} else {
    Invoke-Action -Description "aqt install-tool windows desktop tools_opensslv3_x64 qt.tools.opensslv3.win_x64 -O $QtRoot" -Action {
        New-Item -ItemType Directory -Force -Path $QtRoot | Out-Null
        & $pythonExe -m aqt install-tool windows desktop tools_opensslv3_x64 qt.tools.opensslv3.win_x64 -O $QtRoot
        if ($LASTEXITCODE -ne 0) { throw "aqt install-tool for OpenSSL 3 failed (exit code $LASTEXITCODE)." }
    }
}

# ---------------------------------------------------------------------------
# 7. Summary & runner .env snippet
# ---------------------------------------------------------------------------
Write-Step "Runner .env snippet (keep off global PATH)"
$vs2022Resolved = if ($vs2022Path) { $vs2022Path } else { 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools' }
$vcvars64 = Join-Path $vs2022Resolved 'VC\Auxiliary\Build\vcvars64.bat'
$isccExe = 'C:\Program Files (x86)\Inno Setup 6\ISCC.exe'
$cmakeDir = 'C:\Program Files\CMake\bin'
$pwshDir = 'C:\Program Files\PowerShell\7'

@"
QT_ROOT=$qtArchDir
Qt6_DIR=$qtArchDir\lib\cmake\Qt6
CMAKE_PREFIX_PATH=$qtArchDir;$openssl3Dir
OPENSSL_ROOT_DIR=$openssl3Dir
INNO_SETUP_ISCC=$isccExe
VS2022_VCVARS=$vcvars64
NINJA_EXE=$targetNinja
CMAKE_BUILD_PARALLEL_LEVEL=8
PATH=$ToolsDir;$cmakeDir;$pwshDir;C:\Program Files\Git\cmd;C:\windows\system32;C:\windows;C:\windows\System32\Wbem;C:\windows\System32\WindowsPowerShell\v1.0\
"@ | Write-Host

Write-Host "`nDone. Run update-windows-ci-deps.ps1 periodically to check versions and update tools." -ForegroundColor Green
