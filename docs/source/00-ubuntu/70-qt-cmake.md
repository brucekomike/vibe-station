# Qt 6 C++ development

Optional Ubuntu toolchain layer for building Qt Widgets projects such as Kore. It uses distro
packages and the same CMake/CTest workflow as the project's CI; it does not add Qt to the minimum
base workstation install.

| tool | version | source | use |
| --- | --- | --- | --- |
| CMake | 3.16 or newer for Kore | Ubuntu archive | configure/build |
| C++ compiler | C++17 | `build-essential` | compile application and tests |
| Qt 6 Widgets / Test | Ubuntu archive version | `qt6-base-dev`, `qt6-base-dev-tools` | GUI and tests |

## Install the project dependencies

Kore's CI installs the following on Ubuntu 24.04. Install the same package names on this Ubuntu
workstation; the archive selects versions for the OS release:

```bash
sudo apt update
sudo apt install --yes build-essential cmake qt6-base-dev qt6-base-dev-tools
```

Add `libfuse2` only when building or running the AppImage packaging workflow; it is not needed to
compile or test the application.

## Build and test

From the project root, use a fresh build directory for this compiler/Qt combination:

```bash
cmake -S . -B build/ubuntu-qt6 -DCMAKE_BUILD_TYPE=Debug
cmake --build build/ubuntu-qt6 --parallel
ctest --test-dir build/ubuntu-qt6 --output-on-failure
```

Kore needs Qt 6 Widgets and Test. If CMake cannot find Qt6, check that the development packages are
installed and inspect CMake's package path before changing the project configuration. See the
[cross-platform Qt workflow](../50-development/40-qt-development.md) for shared project commands and
release packaging.

## inspect versions and paths

```bash
cmake --version
c++ --version | head -1
apt-cache policy cmake build-essential qt6-base-dev qt6-base-dev-tools
/usr/lib/qt6/bin/qmake6 -query QT_VERSION
dpkg -L qt6-base-dev | grep 'Qt6Config.cmake$'
```
