# package acquisition

**winget** is the acquisition path on this station — **v1.30.310**, reported by `winget --version`
while `winget list` names the owning package `App Installer 1.30.309.0`. Read the version from
`winget --version`; the two numbers are not the same string and neither is wrong.

```bash
winget source list
```

```text
Name        Argument                                      Explicit
------------------------------------------------------------------
msstore     https://storeedgefd.dsx.mp.microsoft.com/v9.0 false
winget      https://cdn.winget.microsoft.com/cache        false
winget-font https://cdn.winget.microsoft.com/fonts        true
```

three sources are configured, one of them a font archive added on this machine. `choco` 2.7.3 is
also on the box, and it owns one package that matters — see below.

## where the packages land

`winget install` of a portable package unpacks it under the user profile and appends its directory
to the **user** `PATH`, which is why these two are reachable straight from Git Bash:

```bash
powershell.exe -NoProfile -Command "([Environment]::GetEnvironmentVariable('Path','User') -split ';')"
```

```text
C:\Users\brucekomike\AppData\Local\Programs\Python\Python312\Scripts\
C:\Users\brucekomike\AppData\Local\Programs\Python\Python312\
C:\Users\brucekomike\AppData\Local\Programs\Python\Launcher\
C:\Ruby34-x64\bin
C:\Users\brucekomike\AppData\Local\Microsoft\WindowsApps

C:\Program Files\Huawei\DevEco Studio\bin
C:\Users\brucekomike\AppData\Roaming\npm
C:\Users\brucekomike\AppData\Local\Microsoft\WinGet\Packages\GNU.Nano_Microsoft.Winget.Source_8wekyb3d8bbwe
C:\Users\brucekomike\AppData\Local\Programs\glab
C:\Users\brucekomike\AppData\Local\Microsoft\WinGet\Packages\Kitware.CMake_Microsoft.Winget.Source_8wekyb3d8bbwe\cmake-4.4.4-windows-x86_64\bin
C:\Users\brucekomike\AppData\Local\Microsoft\WinGet\Packages\Ninja-build.Ninja_Microsoft.Winget.Source_8wekyb3d8bbwe
```

The blank line after `WindowsApps` is a real empty entry in the stored value — `PATH` tools that
split on `;` and treat an empty component as "current directory" will pick up odd binaries here.

the layout under `%LOCALAPPDATA%\Microsoft\WinGet\Packages` is
`<Id>_<source>` and then whatever the upstream archive contains, so a CMake path embeds its own
version:

```text
Kitware.CMake_Microsoft.Winget.Source_8wekyb3d8bbwe\cmake-4.4.4-windows-x86_64\bin\cmake.exe
Ninja-build.Ninja_Microsoft.Winget.Source_8wekyb3d8bbwe\ninja.exe
```

````{warning}
The package directory embeds the version, so any install that moves CMake to a new release moves
`cmake.exe` to a new path. A script that hard-codes `cmake-4.4.4-windows-x86_64` is broken by an
ordinary upgrade. Resolve with a glob, the way `src/windows/msvc-env.sh` does, or install the
machine-wide CMake build under `C:\Program Files\CMake\bin` and accept that it needs elevation.
````

## app execution aliases

`%LOCALAPPDATA%\Microsoft\WindowsApps` holds the store stubs, and they shadow real commands with a
helpful-looking lie:

```bash
command -v python3 && python3 --version
```

```text
/c/Users/brucekomike/AppData/Local/Microsoft/WindowsApps/python3
Python was not found; run without arguments to install from the Microsoft Store, or disable this
shortcut from Settings > Apps > Advanced app settings > App execution aliases.
```

```bash
python --version; py -3 --version
```

```text
Python 3.12.10
Python 3.12.10
```

`python3` does not exist here even though Python 3.12.10 is installed for the user. Anything
imported from the linux side of this repo that calls `python3` — `bin/venv.sh` is the example —
hits this stub, not Python. Use `python` or the launcher `py -3`.

## the list

`src/windows/packages.txt` is what this station insists on, one winget id per line:

````{literalinclude} ../../../src/windows/packages.txt
:language: text
````

every id in it was resolved with `winget list --id <id>` on this machine. to reproduce the set,
comments stripped, one install per line — this has **not** been run here, since installing over a
working tool chain is not a read-only check:

```bash
grep -vE '^[[:space:]]*(#|$)' src/windows/packages.txt |
  while read -r id _; do winget install --id "$id" --scope user; done
```

````{note}
There is no `--dry-run` for `winget install` in v1.30: pass it and winget prints the whole usage
block instead of resolving the package. The read-only resolution check is `winget show`:

```bash
winget show --id Kitware.CMake --accept-source-agreements
```

```text
Found CMake [Kitware.CMake] Version: 4.4.4
```

`winget export` / `winget import` exist and dump the whole machine, but the hand-edited list above
is what this section keeps — same reason the macports station keeps `ports.txt`: an export records
whatever happened to be installed, not what the station wants.
````

## chocolatey owns node

```bash
choco list
```

```text
Chocolatey v2.7.3
chocolatey 2.7.3
nodejs 24.19.0
nodejs.install 24.19.0
3 packages installed.
```

`winget list` shows the same runtime as `OpenJS.NodeJS.24 24.19.0` with `24.22.3` offered —
because winget is reading the Add/Remove Programs entry, not installing it. The owning package is
chocolatey's:

```bash
ls "/c/ProgramData/chocolatey/lib/nodejs.install/"
```

```text
legal/
nodejs.install.nupkg
nodejs.install.nuspec
tools/
```

so `winget upgrade --id OpenJS.NodeJS.24` would drop a second Node under `C:\Program Files\nodejs`
on top of the choco install. Upgrade node with `choco upgrade nodejs.install` (elevated) or leave
it at 24.19.0. npm is 11.17.0 and its global prefix is `%APPDATA%\npm`, which carries one package:
`@deveco/deveco-code 0.1.10`.

````{note}
`choco list --local-only` is gone in 2.x — it is now a hard error,
`Invalid argument --local-only. This argument has been removed from the list command`. Plain
`choco list` already means "installed here".
````

## upgrade candidates as of 2026-11-24

from `winget list` — installed, then offered:

| package | installed | available | note |
| --- | --- | --- | --- |
| `Git.Git` | 2.55.0.3 | 2.56.1 | see [repo access](40-git-cli.md) |
| `GitHub.cli` | 2.103.3 | 2.105.0 | installed, not authenticated |
| `GLab.GLab` | 1.128.0 | 1.131.0 | glab prints this banner itself on every command |
| `Kitware.CMake` | 4.4.4 | — | current |
| `Ninja-build.Ninja` | 1.13.2 | — | current |
| `Python.Python.3.12` | 3.12.10 | — | current within the 3.12 line |
| `Microsoft.VisualStudio.Community` | 18.11.3 | 18.12.1 | the default toolchain |
| `Microsoft.VisualStudio.BuildTools` | — | — | **not tracked by winget**; see below |
| `MSYS2.MSYS2` | 20260927 | — | |
| `ClashVergeRev.ClashVergeRev` | 2.5.10 | — | the proxy, see [repo access](40-git-cli.md) |

## the two Visual Studios

`winget list --id Microsoft.VisualStudio.BuildTools` prints nothing: the 2022 Build Tools are on
disk and in `vswhere`, but winget does not own them —

```bash
"/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe" -all -products '*'
```

```text
instanceId: 31f4aa93
installationName: VisualStudio/17.14.44+37827.9
installationPath: C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools
displayName: Visual Studio Build Tools 2022
```

…the second instance being `Visual Studio Community 2026` at
`C:\Program Files\Microsoft Visual Studio\18\Community`. Because winget cannot see the Build Tools,
`winget upgrade --all` will never touch them, and because both install a C++ toolset, upgrades of
either one change which `cl` the fallback in [build toolchain](20-build-toolchain.md) selects.

The install line that put the 2026 workload on the box — the CMake/Ninja/MSVC combination is not
the default winget install:

```bash
winget install --id Microsoft.VisualStudio.Community --override \
  "--wait --passive --norestart --add Microsoft.VisualStudio.Workload.NativeDesktop --includeRecommended"
```

`--override` is what forwards those arguments to the VS installer; without it winget installs the
IDE with no C++ workload and `vcvars64.bat` does not appear. This needs elevation, and a run that
starts the installer silently can end with the consent dialog dismissed — a return code that does
not describe the workload state. Per [base system](10-base.md), confirm
`VC\Auxiliary\Build\vcvars64.bat` exists afterwards, and check the install directory's timestamps,
rather than trusting the exit status.
