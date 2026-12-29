# Qt 6 C++ application workflow

This is the project-level build, test and packaging workflow for Qt 6 desktop applications. Package
installation stays in each platform section; this page uses [Kore](https://github.com/brucekomike/kore)
as a concrete example.

| tool or component | requirement / example | source | role |
| --- | --- | --- | --- |
| CMake | 3.16 or newer | platform package manager | configure and build |
| C++ compiler | C++17 | platform toolchain | compile application and tests |
| Qt 6 Widgets | Qt 6 | platform package / kit | desktop GUI |
| Qt 6 Test | Qt 6 | platform package / kit | unit tests |

Kore's `CMakeLists.txt` requires Qt 6 components `Widgets` and `Test`, sets C++17, and enables
`AUTOMOC`, `AUTORCC` and `AUTOUIC`. Its test targets link to `Qt6::Test` and `Qt6::Widgets`.

## Platform setup

Keep platform-specific installation instructions in each platform section:

| platform | Qt package or kit | setup notes |
| --- | --- | --- |
| Ubuntu | `qt6-base-dev` and `qt6-base-dev-tools` | [Ubuntu Qt/CMake setup](../00-ubuntu/70-qt-cmake.md); CI uses Ubuntu 24.04 |
| Debian | `qt6-base-dev` and `qt6-base-dev-tools` | Kore also builds/tests in a Debian 12 container |
| Apple Silicon macOS | Homebrew `qtbase` for Widgets/Test | [macOS developer tools](../20-macos/30-dev-tools.md); release CI installs full `qt` for `macdeployqt` |
| Windows | Qt 6.8.3 kit `win64_msvc2022_64` in CI | [Windows build toolchain](../10-windows/20-build-toolchain.md); keep Qt architecture and MSVC kit compatible |
| Intel macOS / MacPorts | optional `qt6-qtbase` port | [MacPorts ports](../21-macos-legacy/20-ports.md); not part of the workstation's baseline port list |

When CMake cannot discover Qt automatically, set `CMAKE_PREFIX_PATH` to the Qt installation
prefix, or set `Qt6_DIR` to the directory containing `Qt6Config.cmake`. Do not mix Qt architectures
or compiler kits (for example, x64 Qt with an ARM build).

## Configure, build and test

From the project root, use a separate build directory for each operating system, compiler, generator
and Qt kit. A configured CMake cache retains the compiler and Qt paths; do not share one build tree
between platforms or toolchain versions.

For single-configuration generators such as Ninja or Make:

```bash
cmake -S . -B build/qt6-debug -DCMAKE_BUILD_TYPE=Debug
cmake --build build/qt6-debug --parallel
ctest --test-dir build/qt6-debug --output-on-failure
```

On macOS with Homebrew's keg-only `qtbase`, provide its prefix during configuration:

```bash
cmake -S . -B build/macos-qt6 -DCMAKE_BUILD_TYPE=Debug \
  -DCMAKE_PREFIX_PATH="$(brew --prefix qtbase)"
cmake --build build/macos-qt6 --parallel
ctest --test-dir build/macos-qt6 --output-on-failure
```

For multi-configuration generators such as Visual Studio, choose the configuration at build and
test time:

```powershell
cmake -S . -B build\windows-qt6
cmake --build build\windows-qt6 --config Debug --parallel
ctest --test-dir build\windows-qt6 -C Debug --output-on-failure
```

Kore also provides `bin/build` for the default configure/build path. Run tests separately with
`ctest --test-dir build --output-on-failure`. CI is the reference for supported dependencies and
per-platform commands: `.github/workflows/ci.yml` builds and tests Ubuntu, Debian, Windows and
macOS.

## Runtime deployment and release packaging

Building successfully is not the same as producing a portable application: a release must include
or locate the required Qt libraries and platform plugins.

Kore's release workflow uses these platform-specific deployment steps:

* Linux: install into an AppDir and use `linuxdeploy` with its Qt plugin to create an AppImage.
* macOS: build `kore.app`, run `macdeployqt` to bundle Qt frameworks, then create a DMG.
* Windows: deploy Qt + app-local MSVC runtime DLLs with `windeployqt --no-compiler-runtime`
  (no `vc_redist.x64.exe`), then package the **2 standard release artifacts** described below.

The CMake project also uses `qt_generate_deploy_app_script` where supported on non-Windows targets.
See `kore/CMakeLists.txt`, `kore/cmake/DeployWindowsRuntime.cmake`, `kore/packaging/package-windows.ps1`,
and `.github/workflows/release.yml`; keep release packaging details there rather than assuming a
development-machine Qt installation makes an artifact portable.

### Windows bundled-DLL test builds

Do **not** rely on prepending Qt's `bin/` directory to `PATH` (or upgrading to MSVC 2026) to avoid
`0xc0000135` (`STATUS_DLL_NOT_FOUND`) when running `ctest`. Deploy Qt 6 and app-local MSVC CRT DLLs
directly into the shared test output directory using a single custom target backed by
`src/windows/DeployWindowsRuntime.cmake`:

````{literalinclude} ../../../src/windows/DeployWindowsRuntime.cmake
:language: cmake
````

Wire one shared `ALL` target in `tests/CMakeLists.txt` under `if(WIN32)` pointing `TARGET_EXE` at
a test binary that uses `QTEST_MAIN` (not `QTEST_APPLESS_MAIN`) so `windeployqt` deploys
`platforms\qwindows.dll` alongside `Qt6Core.dll`, `Qt6Gui.dll`, `Qt6Widgets.dll`, `Qt6Test.dll`, and
the app-local CRT DLLs (`vcruntime140*.dll`, `msvcp140*.dll`). Pass `-DFULL_APP=OFF` to skip
software GL/DXC binaries unused by headless tests.

### Windows Qt bundling and 2-artifact distribution

Every Windows Qt release build must bundle Qt and app-local MSVC CRT DLLs (never assume a target
machine has Qt or a matching Visual C++ Redistributable installed, and avoid shipping the 25 MB
`vc_redist.x64.exe` installer inside bundles) and produce **only 2 release artifacts**:

| variant | artifact | installation & registration | tradeoffs / notes |
| --- | --- | --- | --- |
| 1. Unified standard installer | `<App>-windows.exe` (single Inno Setup 6 `.iss`) | **System-wide (All Users)** (`{commonpf}`), **Per-user (Current User)** (`{localappdata}\Programs`), **or Portable extraction** (no shortcuts, registry entries, or uninstaller; `/PORTABLE` flag for silent mode) | One installer covers managed, unprivileged, and USB/portable installs |
| 2. Monolithic `.exe` | `<App>-monolithic.exe` | None (self-extracting launcher or static Qt build) | Single file to share; SFX stub has first-run unpack latency, static Qt has LGPL/rebuild constraints |

#### Bundling Qt and app-local MSVC CRT DLLs

Copy the built release `<App>.exe` into a clean `staging` directory (avoid mixing `cmake --install`'s
`qt_generate_deploy_app_script` output, which can duplicate `bin\Qt6*d.dll` and `plugins\*d.dll`
debug files) and invoke `DeployWindowsRuntime.cmake` with `-DFULL_APP=ON`:

```powershell
cmake -DTARGET_EXE=staging\<App>.exe -DOUTPUT_DIR=staging -DWINDEPLOYQT=C:\Qt\6.8.3\msvc2022_64\bin\windeployqt.exe -DCONFIG=Release -DFULL_APP=ON -P cmake\DeployWindowsRuntime.cmake
```

The script passes `--no-compiler-runtime` to `windeployqt`, copies `vcruntime140.dll`,
`vcruntime140_1.dll`, `msvcp140.dll`, and `msvcp140_1.dll` from `%VCToolsRedistDir%` (falling back
to VS 2026/2022 Redist folders or `C:\Windows\System32`), and removes any stale `vc_redist.x64.exe`.

````{warning}
**`PATH` shadowing trap (Eclipse Adoptium JDK vs `System32`):**
`C:\Program Files\Eclipse Adoptium\jdk-17.*\bin\` ships older `msvcp140.dll` / `vcruntime140.dll` /
`vcruntime140_1.dll` binaries ahead of `C:\Windows\System32`. Bundling app-local CRT DLLs directly
next to the test and app executables avoids `0xc0000135` (`STATUS_DLL_NOT_FOUND`) regardless of
`PATH`.
````

#### Concrete packaging patterns (from Kore)

Kore implements both artifacts under `kore/packaging/`:

* **Unified standard installer (`packaging/kore-installer.iss`)**: single Inno Setup 6 script using
  `PrivilegesRequired=admin`, `PrivilegesRequiredOverridesAllowed=dialog commandline`, and
  `Uninstallable=not IsPortableMode`. A custom `ModePage` lets users choose **System-wide (All
  Users)** / **Per-user (Current User)** (with Start Menu, optional desktop shortcut, and
  Add/Remove Programs uninstaller) or **Portable extraction** (no shortcuts, registry entries, or
  uninstaller; also selectable silently via `/PORTABLE /DIR=<path>`).
* **Monolithic single-file `.exe` (`packaging/build-monolithic.ps1`)**: zips the staged bundle,
  embeds it as an `RT_RCDATA` resource inside a tiny `/MT` C++ launcher
  (`packaging/monolithic-stub.cpp`), and tags the payload with version + SHA-256 prefix. On first
  launch it unpacks with `C:\Windows\System32\tar.exe` into `%LOCALAPPDATA%\<App>\run\<tag>\` and
  executes the real binary.
* **Orchestration (`packaging/package-windows.ps1`)**: cleans staging, deploys release Qt +
  app-local CRT DLLs, builds `kore-windows.exe` and `kore-windows-monolithic.exe`, and removes any
  legacy `kore-windows-portable.exe`.

#### Verify the staged bundle

Check that Qt and MSVC runtime DLLs are present and that no unexpected external DLLs remain:

```powershell
dumpbin /dependents staging\<App>.exe
where.exe msvcp140.dll vcruntime140.dll vcruntime140_1.dll
Get-ChildItem staging -Filter "Qt6*.dll" | Select-Object Name, Length
Get-ChildItem staging -Include "VCRUNTIME140*.dll","MSVCP140*.dll" -Recurse | Select-Object Name
```

## Diagnose discovery and toolchain mismatches

If configuration fails at `find_package(Qt6)`, confirm the development package/kit includes both
Widgets and Test, then inspect the Qt CMake package path. On Homebrew:

```bash
brew --prefix qtbase
find "$(brew --prefix qtbase)" -name Qt6Config.cmake -print
```

For any generator, inspect the cache to see which compiler and generator CMake selected:

```bash
grep -E '^(CMAKE_(CXX_COMPILER|GENERATOR)|Qt6_DIR|CMAKE_PREFIX_PATH)' \
  build/qt6-debug/CMakeCache.txt
```

On Windows, verify that the Qt kit's architecture and MSVC ABI match the active Visual Studio
environment. When switching Qt versions, compilers or generators, configure a new build directory
instead of reusing the old cache.

### Debian/Ubuntu: component names do not map to installed packages

Two measured gaps from a first build of a Qt Quick client on Ubuntu 26.10 (2026-12-01).

`find_package(Qt6 … COMPONENTS Core Gui Network Quick QuickControls2 Test)` resolves the first three
from `qt6-base-dev`, but **`Quick` and `QuickControls2` live in `qt6-declarative-dev`**. The failure is
`Could NOT find Qt6Quick (missing: Qt6Quick_DIR)`, and it hides well: the machine already had the
*runtime* module `qml6-module-qtquick-controls`, so a running QML app is no evidence that a build works.
A component name appears in no installed package name, so "what is present" never reveals "what is missing".

Second gap: `find_package` is not the full dependency list. Once the Qt components resolved, configure
died on a **pkg-config** requirement instead:

```text
Checking for module 'libsecret-1'
  Package 'libsecret-1' not found
CMake Error at FindPkgConfig.cmake:1093: The following required packages were not found:
   - libsecret-1
Call Stack: CMakeLists.txt:37 (pkg_check_modules)
```

Read both `find_package` and `pkg_check_modules` lines before calling an environment ready —
`libsecret-1` needs `libsecret-1-dev`, and neither name contains the other.

### Qt keyword macros rewrite C-library identifiers

The worst-looking error of the build pointed at a system header and named no culprit:

```text
/usr/include/glib-2.0/gio/gdbusintrospection.h:157:25: error: expected unqualified-id before 'public'
```

Line 157 is `GDBusSignalInfo **signals;`. Qt's `qtmetamacros.h` does `#define signals Q_SIGNALS`, and
`Q_SIGNALS` expands to `public:`, so the translation unit contained `… **public: ;` mid-struct. The
project's own include order caused it: the source included its header (which pulls Qt) *before*
`<libsecret/secret.h>` (which pulls gio).

Diagnose it by compiling three minimal translation units rather than by reading the message —
Qt-then-C-library fails, C-library-then-Qt compiles. Fix it with a scoped macro guard rather than by
reordering, because a reordering silently rots the next time anyone adds a Qt header:

```cpp
#pragma push_macro("signals")
#undef signals
#include <libsecret/secret.h>
#pragma pop_macro("signals")
```

The same hazard class applies to `slots`, `emit`, `foreach` and `final` against any C library that uses
those words as identifiers.

### An exit status is not a test result

When the configure step failed, `ctest` still exited **0** and printed `No tests were found!!!` — there
was no `build.ninja`, so no test existed to run. Treat a runner's exit code as evidence only together with
the count line (`100% tests passed, 0 failed out of 6`), and assert on that count in scripts.

## inspect versions and paths

```bash
cmake --version
pkg-config --modversion Qt6Core libsecret-1        # dev packages present?
ls /usr/lib/x86_64-linux-gnu/cmake/Qt6*/Qt6*Config.cmake   # which components CMake can see
ctest --test-dir build --output-on-failure | tail -3       # read the count, not the code
```

On Windows, verify bundled test DLLs and run `ctest` directly without Qt on `PATH`:

```powershell
Get-ChildItem build-win-qt6\tests -Filter "*.dll" | Select-Object Name
Test-Path build-win-qt6\tests\platforms\qwindows.dll
ctest --test-dir build-win-qt6 --output-on-failure
```

Platform-specific Qt and compiler inspection commands live with their setup instructions; use those
pages before diagnosing a missing or mismatched Qt kit.
