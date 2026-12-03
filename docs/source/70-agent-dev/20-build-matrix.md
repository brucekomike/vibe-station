# the build matrix

five repositories, and each one belongs to exactly one or two of the three stations. the rule that
keeps this section honest is at the bottom: a toolchain is acquired through the package manager that
section already documents, never through a download that bypasses it.

| component | language / toolchain | builds on | command | test command |
| --- | --- | --- | --- | --- |
| `vibe-access-manager` | Go, `go.mod` says `go 1.27.1` | any (server-side) | `go build ./...` | `go vet ./... && go test ./...` |
| `vibe-access-client-gtk` | Rust, GTK 4 + libadwaita | ubuntu | `cargo build` | `cargo test` |
| `vibe-access-client-qt` | C++17, Qt 6, CMake | ubuntu, windows, mac | `cmake -G Ninja -S . -B build` | `ctest --test-dir build --output-on-failure` |
| `vibe-access-client-swiftui` | SwiftPM | macOS only | `swift build` | `swift test` |
| `vibe-access-client-winui3` | .NET 8, WinUI 3 | Windows only | `dotnet build VibeAccess.sln` | `dotnet test VibeAccess.sln` |

`swift test` and `dotnet test` are not portable in practice: SwiftUI needs the macOS SDK and WinUI 3
needs the Windows App SDK, so those two cells are the reason the fleet exists. `Package.swift` and
`scripts/make-app-bundle.sh` are the mac entry points; on windows the solution splits
`src/VibeAccess.Core` (testable anywhere .NET runs) from `src/VibeAccess.App` (needs the app SDK).

## the branch that holds most of the tests

the BitTorrent delivery work is still on unmerged branches in four of the repos
(`brucekomike/bt-manager`, `-gtk`, `-winui`, `-docs`; `-qt` and `-swiftui` have none) and **the test
suites live there, not on `main`** — `tests/VibeAccess.Core.Tests/{Bencode,BtDownload,BtFixtures,IndexBt,InstallerBt,TorrentPin}Tests.cs`
are all added by `brucekomike/bt-winui`. a green `dotnet test` on `main` therefore proves much less than
it looks like it proves. check which branch a suite is on before trusting a count:

```bash
git log --oneline main..brucekomike/bt-winui
git diff --stat main...brucekomike/bt-winui -- tests
```

## where each dependency comes from

| station | manager | what it supplies here | documented in |
| --- | --- | --- | --- |
| ubuntu | `apt` | `cmake`, `qt6-base-dev`, `libgtk-4-dev`, `libadwaita-1-dev`, `golang-1.27` | [ubuntu base](../00-ubuntu/10-base.md) |
| macOS | MacPorts (`/opt/local`, one port tree, no homebrew) | `cmake`, `ninja`, `qt6` | [macports](../21-macos-legacy/20-ports.md) |
| windows | winget, chocolatey for the one package it already owns | `Kitware.CMake`, `Ninja-build.Ninja`, `Microsoft.DotNet.SDK.8` | [winget](../10-windows/30-winget.md) |

for windows, note that the MSVC compiler lives at `C:\Program Files\Microsoft Visual Studio\18` and is
deliberately **not on `PATH`** — see [build toolchain](../10-windows/20-build-toolchain.md) — so a Qt
build there goes through the helper scripts in `src/windows/` rather than a bare `cl`.

## two acquisition paths that failed, and what replaced them

measured on 2026-12-01 while setting this up:

1. **`docker run golang:1.27` is not a substitute for the apt package here.** the pull started, then
   the registry refused to authorise:

   ```text
   failed to resolve reference "docker.io/library/golang:1.27":
   failed to authorize: failed to fetch oauth token:
   Post "https://auth.docker.io/token": EOF
   ```

   docker hub is reachable intermittently at best from this network, so a container that has not already
   been pulled cannot be treated as a fallback. a locally cached `golang:1.23` is a different Go version
   than `go.mod` asks for, which makes it the wrong tool rather than a close enough one.
2. **the toolchain was already there, off `PATH`.** `command -v go` reported nothing, so the image pull
   looked necessary; it was not. `~/.local/go/bin/go` has existed since **2026-11-03** and reports
   `go version go1.27.4 linux/amd64`. the whole docker detour was spent re-solving a problem that had
   been solved in a user-space tarball weeks earlier, because the check was `command -v` instead of
   "does a usable binary already exist on this machine".
3. **when a mirror is genuinely needed, the CN mirrors are the working path.**
   `https://mirror.nju.edu.cn/golang/` and `https://golang.google.cn/dl/` both answered `200` and
   `https://mirrors.ustc.edu.cn/golang/` answered `302`, so a user-space install needs no sudo:

   ```bash
   curl -sSL -o /tmp/go.tgz https://mirror.nju.edu.cn/golang/go1.27.1.linux-amd64.tar.gz
   tar -C ~/.local -xzf /tmp/go.tgz && ~/.local/go/bin/go version
   ```

````{warning}
`apt install` and `winget install` of a machine-wide package both require elevation, and on this
laptop `sudo` is interactive-only. an agent driving the fleet therefore has two legitimate moves: hand
the exact command to the person sitting at the machine, or find the user-space equivalent. guessing at
credentials, or wrapping the command until the prompt disappears, is neither.
````
