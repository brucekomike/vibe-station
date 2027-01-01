# macos — apple silicon and homebrew

the native toolchain for **M-series Macs**: arm64 macOS, Apple's command line tools, and Homebrew
under `/opt/homebrew`. Keep this separate from [the Intel/MacPorts legacy station](../21-macos-legacy/index.md):
the prefixes and package managers are deliberately not mixed.

versions below were read from the Apple Silicon workstation on **2026-11-30**. Homebrew formulae
move continuously; `src/macos/Brewfile` records the baseline package names, while commands on each
page re-read the installed versions.

## at a glance

| layer | tool | version | installed from | page |
| --- | --- | --- | --- | --- |
| base | macOS | 27.2.1, arm64 | software update | [base system](10-base.md) |
| base | Xcode / command line tools | 27.2 / 27.2.0.0.1792721180 | Apple | [base system](10-base.md) |
| packages | Homebrew | 7.0.16, prefix `/opt/homebrew` | upstream installer | [Homebrew](20-homebrew.md) |
| dev | Bash | 5.3.20 | Homebrew | [developer tools](30-dev-tools.md) |
| dev | Node.js | 26.13.1 | Homebrew | [developer tools](30-dev-tools.md) |
| dev | Python | 3.12.16 and 3.15.2 | Homebrew | [developer tools](30-dev-tools.md) |
| dev | Qt 6 (`qtbase`) | 6.x | Homebrew | [developer tools](30-dev-tools.md) |
| git | Git | 2.54.0 (Apple Git) | Xcode command line tools | [git CLIs](40-git-clis.md) |
| git | `gh` / `glab` | 2.103.3 / 1.126.0 | Homebrew | [git CLIs](40-git-clis.md) |
| audio | DAWs & plugins | Cubase 16 / Logic 13 / REAPER 7.86 / SV2 Pro 2.3 / 47 VST3 + 49 AU | system installers | [audio/DAW toolchain](50-audio-daw-toolchain.md) |

## re-reading the summary

```bash
uname -m; sw_vers
xcode-select -p; xcodebuild -version
brew --version; brew --prefix
git --version; gh --version | head -1; glab --version | head -1
bash --version | head -1; node --version; python3.12 --version; python3 --version
```

```{toctree}
:hidden:
:maxdepth: 2
10-base
20-homebrew
30-dev-tools
40-git-clis
50-audio-daw-toolchain
installed-inventory
```
