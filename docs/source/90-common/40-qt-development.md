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
| Apple Silicon macOS | Homebrew `qtbase` for Widgets/Test | [macOS developer tools](../50-macos/30-dev-tools.md); release CI installs full `qt` for `macdeployqt` |
| Windows | Qt 6.8.3 kit `win64_msvc2022_64` in CI | [Windows build toolchain](../40-windows/20-build-toolchain.md); keep Qt architecture and MSVC kit compatible |
| Intel macOS / MacPorts | optional `qt6-qtbase` port | [MacPorts ports](../51-macos-legacy/20-ports.md); not part of the workstation's baseline port list |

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
* Windows: deploy Qt runtime files with `windeployqt`, then create installer and portable packages.

The CMake project also uses `qt_generate_deploy_app_script` where supported. See
`kore/CMakeLists.txt` and `.github/workflows/release.yml`; keep release packaging details there rather
than assuming a development-machine Qt installation makes an artifact portable.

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

## inspect versions and paths

```bash
cmake --version
```

Platform-specific Qt and compiler inspection commands live with their setup instructions; use those
pages before diagnosing a missing or mismatched Qt kit.
