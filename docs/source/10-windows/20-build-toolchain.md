# build toolchain

cmake + ninja + MSVC, driven from Git Bash. No IDE is opened to build anything, and no `nmake` or
MSBuild generator is used: the workspace configures with `-G Ninja` inside a developer
environment that bash starts itself.

| component | version | where |
| --- | --- | --- |
| `cmake` | 4.4.4 | `%LOCALAPPDATA%\Microsoft\WinGet\Packages\Kitware.CMake_Microsoft.Winget.Source_8wekyb3d8bbwe\cmake-4.4.4-windows-x86_64\bin` |
| `ninja` | 1.13.2 | `%LOCALAPPDATA%\Microsoft\WinGet\Packages\Ninja-build.Ninja_Microsoft.Winget.Source_8wekyb3d8bbwe` |
| Visual Studio Community 2026 | 18.11.12328.437 (`vswhere`) | `C:\Program Files\Microsoft Visual Studio\18\Community` |
| MSVC toolset (default) | 14.51.36231 — `cl` 19.51.36260 | `…\18\Community\VC\Tools\MSVC\14.51.36231` |
| Visual Studio Build Tools 2022 | 17.14.37827.9 (`vswhere`) | `C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools` |
| MSVC toolset (fallback) | 14.44.35207 — `cl` 19.44.35229 | `…\2022\BuildTools\VC\Tools\MSVC\14.44.35207` |
| Windows SDK | 10.0.26100.0, the only one installed | `C:\Program Files (x86)\Windows Kits\10` |

read the installs back without opening the IDE:

```bash
"/c/Program Files (x86)/Microsoft Visual Studio/Installer/vswhere.exe" -all -products '*'
ls "/c/Program Files/Microsoft Visual Studio/18/Community/VC/Tools/MSVC"
ls "/c/Program Files (x86)/Microsoft Visual Studio/2022/BuildTools/VC/Tools/MSVC"
ls "/c/Program Files (x86)/Windows Kits/10/Include"
```

## the toolchain is not on PATH

```bash
command -v cl || echo "cl is not in bash's PATH"
```

```text
cl is not in bash's PATH
```

that is not a broken install. `cl.exe`, its `include/` and `lib/` trees exist, but they are only
usable once `vcvars64.bat` has published them into a process environment. the same is true of the
Windows SDK headers, `%WindowsSdkDir%` and the `%VCTools*%` variables.

````{warning}
The two toolsets are **both** installed, and CMake picks whichever one the environment it was
launched from points at. Nothing about `cmake --version` tells you which `cl` it will use — read
the generated cache instead:

```bash
grep -aE '^CMAKE_(CXX_COMPILER|GENERATOR)' build/CMakeCache.txt
```

```text
CMAKE_CXX_COMPILER:FILEPATH=C:/Program Files/Microsoft Visual Studio/18/Community/VC/Tools/MSVC/14.51.36231/bin/Hostx64/x64/cl.exe
CMAKE_GENERATOR:INTERNAL=Ninja
```
````

## why `vcvars64.bat` has to run inside cmd

`vcvars64.bat` is a batch file: it mutates the environment of the **cmd process that calls it**.
Sourcing it from bash either changes nothing, or, if the script imports its `PATH` by hand, puts
Windows-format entries into an msys shell that cannot use them. So bash never absorbs the
environment — instead it writes a `.bat`, and each build step is one `cmd` process that has already
called `vcvars64.bat`:

```text
bash  ->  writes %TEMP%\msvc-env-<pid>.bat  ->  cmd //c that file  ->  exit status back to bash
```

`src/windows/msvc-env.sh` is the helper that does it — source it and use `run_in_msvc`:

````{literalinclude} ../../../src/windows/msvc-env.sh
:language: bash
````

cmake and ninja are found through the winget package directories, with the machine-wide installer
locations tried first as fallbacks. the VS search order is deliberate: the major-version folder
`18` (VS 2026) is looked for before `2022`, and `18` lives in 64-bit `Program Files`, not
`(x86)` — so a script that hard-codes 2022 paths silently keeps the old compiler.

````{warning}
Never **pipe** the `call` to `vcvars64.bat`. A piped `call` runs in a child context and the
environment it builds is thrown away; the batch then fails with a misleading
`The system cannot find the path specified`. Redirection is safe — plain, `>NUL`, and
`>NUL 2>&1` all leave `%VCToolsVersion%` set. Checked on this machine by re-running the call with
each form and testing the variable.
````

## reading the compiler version out of a localized banner

```bash
source src/windows/msvc-env.sh
run_in_msvc 'cl' 2>&1 | grep -aoE '1[0-9]\.[0-9]+\.[0-9]+' | head -1
```

```text
19.51.36260
```

the VS 2026 `cl` banner is English (`Microsoft (R) C/C++ Optimizing Compiler Version 19.51.36260
for x64`); the 2022 Build Tools banner on this box comes out in Chinese, and a console sitting on
code page 437 renders its GBK bytes as `?`. `grep -i version` therefore matches one install and
misses the other. Either match the digits, or skip `cl` entirely and print the variables, which are
not localized:

```text
VCToolsVersion=14.51.36231
VCToolsInstallDir=C:\Program Files\Microsoft Visual Studio\18\Community\VC\Tools\MSVC\14.51.36231\
WindowsSdkVersion=10.0.26100.0\
```

## generators

```bash
cmake --help 2>&1 | grep -a '\* Visual Studio'
```

```text
* Visual Studio 18 2026        = Generates Visual Studio 2026 project files.
```

the `*` marks the generators supported on this platform, and `Ninja` / `Ninja Multi-Config` are
listed with them. The VS generator being listed is not the same as the workspace using it — that
was never tried here. Ninja inside `vcvars64.bat` is what the JUCE build does, because one
generator and one compiler then cover every plugin target, and there is no per-configuration IDE
detection in the cache. There is no `make` on this machine either, so a project's POSIX `Makefile`
is not a build entry point here — see [docs build chain](50-docs-build.md).

## Qt 6 desktop projects

Kore is a C++17 Qt Widgets application; CMake requires Qt 6 `Widgets` and `Test`. Its Windows CI
uses Qt 6.8.3 with the `win64_msvc2022_64` kit through `install-qt-action@v4` on `windows-2022`.
For local builds, install a Qt 6 kit matching the active x64 MSVC toolchain; the machine's default
VS 2026 compiler and the CI's VS 2022 Qt kit are distinct toolchain choices.

After entering a matching Visual Studio developer environment, set `CMAKE_PREFIX_PATH` to the Qt
kit root if CMake does not discover Qt automatically:

```powershell
cmake -S . -B build\qt6 -DCMAKE_PREFIX_PATH="C:\Qt\6.8.3\msvc2022_64"
cmake --build build\qt6 --config Release --parallel
ctest --test-dir build\qt6 -C Release --output-on-failure
```

Adjust the prefix and configuration to the installed kit. Confirm the selected compiler and Qt
package in `CMakeCache.txt` before troubleshooting the source; see the
[cross-platform Qt workflow](../50-development/40-qt-development.md) for Windows Qt bundling
(`windeployqt --release --compiler-runtime`), the 3-variant release packaging standard (portable
bundle, monolithic `.exe`, dual-mode installer), and the Eclipse Adoptium JDK `PATH` shadowing trap.

## a toolchain switch invalidates more than the top cache

```bash
ls -d build/juce_build/tools build/vst3_helpers; cat build/.vcvars
```

```text
build/juce_build/tools  build/vst3_helpers
C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat
```

CMake records the compiler it found and will not re-detect it, and JUCE nests **its own** CMake
caches for `juceaide` and the VST3 helpers. Deleting only the top-level `CMakeCache.txt` after
moving between toolsets leaves a 2026-era cache header paired with a 19.44 compiler. The workspace
handles it by stamping the chosen `vcvars` path into `build/.vcvars` and wiping the whole `build/`
tree when the stamp changes — that is what the recorded line above is.

## Git line endings (LF for cross-platform scripts)

Because build and packaging scripts are driven from Git Bash and shared with Linux/macOS, configure
Git on Windows to leave LF line endings intact on checkout and normalize any CRLF back to LF on
commit:

```bash
git config --global core.autocrlf input
```

| setting | checkout | commit | recommendation |
| --- | --- | --- | --- |
| `core.autocrlf=true` (Windows default) | converts LF → CRLF | converts CRLF → LF | Avoid for repos with `.sh` scripts or TSV manifests |
| `core.autocrlf=input` | leaves LF as LF | converts CRLF → LF | **Standard** for cross-platform repos on Windows |
| `core.autocrlf=false` | untouched | untouched | Leaves accidental CRLF in history |

````{warning}
**`manifest.tsv` / shell script CRLF trap:**
With `core.autocrlf=true`, a Windows checkout turns LF-delimited files such as `bk-skills`'s
`manifest.tsv` into CRLF. Empty lines then contain a trailing `\r`, causing `scripts/build-bundle.sh`
to fail with `build-bundle: malformed manifest line: `. After switching to `core.autocrlf input`,
re-checkout affected files (or verify no `\r\n` remains) before running shell packagers.
````

Inspect the active setting:

```bash
git config --global --get core.autocrlf
```

## proving the chain works

`src/windows/smoke-build.sh` configures and builds a one-file C++ target in a temp tree, the same
way the real workspace does it, then prints the compiler the cache chose and runs the executable:

````{literalinclude} ../../../src/windows/smoke-build.sh
:language: bash
````

```bash
bash src/windows/smoke-build.sh
```

```text
-- Check for working CXX compiler: C:/Program Files/Microsoft Visual Studio/18/Community/VC/Tools/MSVC/14.51.36231/bin/Hostx64/x64/cl.exe - skipped
-- Configuring done (1.9s)
-- Generating done (0.0s)
[1/2] Building CXX object CMakeFiles\smoke.dir\hello.cpp.obj
[2/2] Linking CXX executable smoke.exe
CMAKE_CXX_COMPILER:FILEPATH=C:/Program Files/Microsoft Visual Studio/18/Community/VC/Tools/MSVC/14.51.36231/bin/Hostx64/x64/cl.exe
CMAKE_GENERATOR:INTERNAL=Ninja
msvc=1951
```

`msvc=1951` is the program printing `_MSC_VER`, so that line is the proof the binary is the one
that was just linked against 14.51.
