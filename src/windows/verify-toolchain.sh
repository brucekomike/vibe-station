#!/usr/bin/env bash
# Print every version the 10-windows section claims, in the order the pages state it.
# Usage: bash src/windows/verify-toolchain.sh          (from anywhere, in Git Bash)
#
# Read-only: no installs, no elevation, no writes outside a temp tree. The MSVC lines
# are the only ones that need cmd, because cl and its version variables exist only
# inside the vcvars environment.

sec() { printf '\n== %s ==\n' "$1"; }

sec "os and hardware"
powershell.exe -NoProfile -Command '
$os  = Get-CimInstance Win32_OperatingSystem
$cs  = Get-CimInstance Win32_ComputerSystem
$cpu = Get-CimInstance Win32_Processor
$cv  = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
$fs  = Get-ItemProperty "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem"
$win = [Security.Principal.WindowsIdentity]::GetCurrent()
$app = New-Object Security.Principal.WindowsPrincipal $win
"caption      : $($os.Caption)"
"version      : $($os.Version).$($cv.UBR)"
"displayVer   : $($cv.DisplayVersion)"
"hostname     : $($cs.Name)  ($($cs.Manufacturer) $($cs.Model))"
"cpu          : $($cpu.Name)"
"logical      : $($cpu.NumberOfLogicalProcessors)"
"ram_gb       : $([math]::Round($cs.TotalPhysicalMemory/1GB,1))"
"longPaths    : $($fs.LongPathsEnabled)"
"psVersion    : $($PSVersionTable.PSVersion)"
"thisTokenAdm : $($app.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))"' 2>&1 | tr -d '\r'

sec "shells"
printf 'bash   : %s  (%s)\n' "$BASH_VERSION" "$(command -v bash)"
uname -a

sec "git and repo clis"
git --version
glab --version 2>&1 | head -1
gh --version 2>&1 | head -1 || echo "gh: not installed"
winget --version
choco --version 2>/dev/null | tail -1 || echo "choco: not installed"

sec "build toolchain (outside cmd)"
cmake --version | head -1
ninja --version
source "$(dirname "$0")/msvc-env.sh"
printf 'vcvars : %s\n' "${VCVARS:-none}"

sec "msvc toolset (inside cmd)"
tmpbat=$(cygpath -u "$(cmd //c echo '%TEMP%' | tr -d '\r')")/toolchain-probe.bat
{   echo '@echo off'
    echo "call \"$(cygpath -w "${VCVARS:-/nonexistent}")\" >NUL"
    echo 'echo VCToolsVersion=%VCToolsVersion%'
    echo 'echo VCToolsInstallDir=%VCToolsInstallDir%'
    echo 'echo WindowsSdkVersion=%WindowsSdkVersion%'
    echo 'cl'
    echo 'exit /b 0'
} > "$tmpbat"
# cl's banner is localized on some installs, so match the version digits, not the word.
cmd //c "$(cygpath -w "$tmpbat")" 2>&1 | tr -d '\r' | grep -aE 'VCToolsVersion=|VCToolsInstallDir=|WindowsSdkVersion=|[0-9]+\.[0-9]+\.[0-9]+' | head -5
rm -f "$tmpbat"

sec "docs chain"
python --version 2>&1
py -3 --version 2>&1
python -m pip --version 2>&1 | head -1
python -c 'import sphinx; print("sphinx(global):", sphinx.__version__)' 2>/dev/null \
    || echo "sphinx(global): not installed"
node --version

sec "outbound proxy"
powershell.exe -NoProfile -Command '
$s = Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings"
$p = ($s.ProxyServer -split ":")[-1]
"ProxyEnable : $($s.ProxyEnable)"
"ProxyServer : $($s.ProxyServer)"
"NoProxyFor  : [$($s.NoProxyFor)]"
"listening   : $((Test-NetConnection -ComputerName 127.0.0.1 -Port $p -WarningAction SilentlyContinue).TcpTestSucceeded)"' 2>&1 | tr -d '\r'
