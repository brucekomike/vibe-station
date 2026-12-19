# JUCE audio plugin development workflow

This is the project-level setup, asset export, cross-platform build, and installer packaging
workflow for JUCE C++20 audio plugins (VST3, AU, AUv3, Standalone), including Kontakt-to-JUCE
instrument ports such as `YANG-JUCE`.

| tool or component | requirement / verified | source | role |
| --- | --- | --- | --- |
| JUCE | 9.x | `../JUCE` or `C:\JUCE` | C++20 audio/GUI framework & `juceaide` |
| CMake | >= 3.22 (4.5.1 macOS / 4.4.4 Win) | Homebrew / `winget` (`Kitware.CMake`) | cross-platform build configuration |
| Ninja | 1.13.2 (Win) / Xcode / Make | Homebrew / `winget` (`Ninja-build.Ninja`) | native compilation |
| MSVC Build Tools | VS 2022 17.14.45 (`ARM64` + `x86.x64`) | `winget` (`Microsoft.VisualStudio.2022.BuildTools`) | Windows `arm64` & `amd64` compilation |
| Inno Setup | 6.x (`ISCC.exe`) | `winget` (`JRSoftware.InnoSetup`) | Windows `.exe` installer packaging |
| Xcode | 27.x (macOS + iOS SDK) | App Store / Apple Developer | macOS `.app`/`.component`/`.vst3` & iPadOS `AUv3` |
| Kontakt 7 + Creator Tools | 7.x (Lua 5.1+ host) | Native Instruments | optional: exports zone/group metadata from `.nki` to JSON |

## Platform setup

- **macOS**: Install CMake via Homebrew (`brew install cmake`). Point `-DJUCE_DIR=/path/to/JUCE`
  at your local JUCE checkout. Use Apple's built-in `pkgbuild` and `productbuild` for `.pkg`
  installers.
- **iPadOS (`AUv3` + `Standalone`)**: Uses the same CMake configuration with `-G Xcode` and
  `-DCMAKE_SYSTEM_NAME=iOS`. Set `XCODE_ATTRIBUTE_TARGETED_DEVICE_FAMILY "2"` (iPad) and bundle
  assets under a non-reserved subfolder (e.g. `YangData/`) inside `YANG.app` rather than a
  top-level `Resources/` folder so iOS shallow-bundle `codesign` succeeds.
- **Windows 11 ARM64 (`BK-x13s` — `arm64` & `amd64`)**: Install `Kitware.CMake`,
  `Ninja-build.Ninja`, `JRSoftware.InnoSetup`, and `Microsoft.VisualStudio.2022.BuildTools`
  with `--add Microsoft.VisualStudio.Workload.VCTools --includeRecommended --add Microsoft.VisualStudio.Component.VC.Tools.ARM64 --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64`.
- **Ubuntu**: Install `cmake`, `ninja-build`, `build-essential`, and JUCE's Linux X11/ALSA/FreeType
  system libraries before configuring.

## Asset & zone export pipeline (Kontakt → JUCE)

For Kontakt-ported instruments, sample mapping and group parameters are exported once from
Kontakt 7 Creator Tools into JSON before building or running the plugin:

1. Open the source `.nki` instrument in **Kontakt 7** (standalone or plugin).
2. Launch **Creator Tools** and connect to the Kontakt instance.
3. Run `scripts/export_zones.lua` from Creator Tools' Script Editor.
4. Place `instrument_zones.json` under `src/instrument_zones.json`, alongside `Resources/pictures/`
   and `Resources/ir_samples/`.

At runtime, `ResourceHelper` searches parent directories (requiring `Resources/pictures/` so it
never stops on a macOS `.app/Contents/Resources/` directory), `YangData/Resources/pictures/`
(iPadOS), `/Library/Application Support/<Vendor>/<Product>/` (macOS `.pkg`), and
`C:\ProgramData\<Vendor>\<Product>\` (Windows installer).

## Configure, build, and package

### macOS (`Standalone`, `AU`, `VST3`, `.pkg`)

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DJUCE_DIR=../JUCE
cmake --build build --parallel
cmake --build build --target package_pkg   # outputs dist/macos/YANG-0.1.0-macOS.pkg
```

### iPadOS (`AUv3` + `Standalone`)

```bash
cmake -S . -B build-ios -G Xcode -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphonesimulator -DJUCE_DIR=../JUCE
cmake --build build-ios --config Release -- -sdk iphonesimulator
```

*(For physical iPad deployment, omit `-sdk iphonesimulator` and select an Apple Developer Team in Xcode.)*

### Windows (`arm64` native & `amd64` cross-compiled on ARM64 host)

Initialize the MSVC environment with `vcvarsall.bat arm64` (for ARM64) or `vcvarsall.bat arm64_amd64`
(for x64/AMD64), then configure with Ninja and package with Inno Setup (`ISCC.exe`):

```bat
call "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvarsall.bat" arm64
cmake -S . -B build-win-arm64 -G Ninja -DCMAKE_BUILD_TYPE=Release -DJUCE_DIR=../JUCE
cmake --build build-win-arm64 --parallel
iscc /DArch=arm64 /DBuildDir=..\build-win-arm64 scripts\yang_installer.iss
```

> **Checklist for CMake-based JUCE targets**:
> - Include `C` and `CXX` in `project(... LANGUAGES C CXX)`.
> - List every `.cpp` in `Source/` in `target_sources(...)` (matching `NewProject.jucer`).
> - Call `juce_generate_juce_header(<TargetName>)` and set `DONT_SET_USING_JUCE_NAMESPACE=1` if
>   custom widget names (such as `ImageButton`) collide with `juce::` classes.

## Inspect versions and paths

```bash
command -v cmake xcodebuild clang++ pkgbuild productbuild
cmake --version && xcodebuild -version
```
