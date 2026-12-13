# MinGW-w64 Win32 C/C++ cross-compilation workflow

Cross-compile pure Win32 C/C++ GUI and Windows Service binaries (`.exe`) from macOS or Ubuntu/Debian Linux without a Windows VM or QEMU, with an optional native MSVC fallback on Windows. Used by `win-node-manager` and `win-ssh-setup`.

| tool | version | source | use |
| --- | --- | --- | --- |
| `mingw-w64` (`x86_64-w64-mingw32-g++`) | distro / Homebrew latest | Homebrew (`mingw-w64`) / `apt` (`mingw-w64`) | cross-compile C/C++ Win32 PE binaries |
| `x86_64-w64-mingw32-windres` | bundled with `mingw-w64` | Homebrew / `apt` | compile `.rc` dialogs, manifests, and `RCDATA` payloads |
| `make` | GNU Make | Xcode CLT / `apt` (`make`) | drive incremental resource + binary builds |
| `curl` | system | macOS / `apt` (`curl`) | fetch vendored archives (e.g. `OpenSSH-Win64.zip`) |
| MSVC (`cl.exe`, `rc.exe`) | VS 2022 / 2026 | [Windows build toolchain](../10-windows/20-build-toolchain.md) | native Windows build alternative (`build.ps1`) |

## Toolchain installation

Install `mingw-w64` on the build host (no QEMU or Wine is required to produce `.exe` artifacts):

```bash
# macOS (Apple Silicon / Intel)
brew install mingw-w64

# Ubuntu / Debian (local or CI)
sudo apt-get update && sudo apt-get install -y mingw-w64 make curl ca-certificates
```

## Makefile & static linking conventions

1. **Compiler & resource compiler:** Set `CXX := x86_64-w64-mingw32-g++` and `WINDRES := x86_64-w64-mingw32-windres`.
2. **Static runtime linking:** Always pass `-static -static-libgcc -static-libstdc++` in `LDFLAGS` so the resulting `.exe` does not depend on `libgcc_s_seh-1.dll`, `libstdc++-6.dll`, or `libwinpthread-1.dll` on target Windows machines.
3. **GUI subsystem:** Pass `-mwindows` when linking Win32 GUI/dialog applications (`WinMain`) so Windows does not spawn a console window.
4. **Unicode & Win32 libraries:** Compile with `-std=c++17 -O2 -DUNICODE -D_UNICODE` and link required Win32 import libraries (`-liphlpapi -lws2_32 -lcomctl32 -lshell32 -ladvapi32 -luser32 -lgdi32`, etc.).
5. **Manifest & resources:** Compile `.rc` files with `$(WINDRES) app.rc -O coff -o out/app.res` to embed Common Controls v6 manifests (`RT_MANIFEST`), icons, dialogs, and optional `RCDATA` bundles (such as `OpenSSH-Win64.zip`).

## Building & CI

```bash
# Cross-compile from macOS or Linux
bash scripts/build-client.sh

# Native build on Windows (PowerShell + MSVC)
.\scripts\build-client.ps1
```

In GitHub Actions or GitLab CI, use `ubuntu-24.04` with `apt-get install -y mingw-w64 make curl ca-certificates` and upload `out/*.exe` as build artifacts.

## Inspect versions and paths

```bash
which x86_64-w64-mingw32-g++ x86_64-w64-mingw32-windres
x86_64-w64-mingw32-g++ --version | head -n 1
file out/*.exe
```
