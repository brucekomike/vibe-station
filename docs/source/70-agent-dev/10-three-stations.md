# the three stations

three machines, three operating systems, one product family. what each one is, how it is reached, and
how that was *determined* rather than assumed — the Orca CLI will not tell you a paired machine's
platform, which is the first thing you need when deciding where a build belongs.

| station | platform | package manager | orca selector | workspace root |
| --- | --- | --- | --- | --- |
| `this-box` | Ubuntu 26.10, Linux x86_64 | `apt` | `local` (this machine) | `~/Workspace` |
| `mac-station` | macOS 14.8.7, Darwin **x86_64** (intel) | **MacPorts** | `--environment <mac>` | `/Users/<user>/Workspace` |
| the windows box | Windows 10.0.26200 | **winget** | `--environment <windows-station>` | `C:\Users\<user>\Documents` |

versions were read off each machine on **2026-12-01**. `mac-station` is the intel mac of
[51-macos-legacy](../51-macos-legacy/index.md) — `uname -m` returning `x86_64` on Darwin is the tell,
and 14.8.7 is consistent with that section's "macOS 14 and 15 are the ceiling for this box".

## pairing is one command on each side

on the machine to be driven, start a headless runtime and read the pairing code it prints:

```text
orca serve
```

then, here:

```text
orca environment add        # takes the orca://pair?... code
orca environment list       # id, name, websocket endpoint
```

`orca host list` also shows them, under `orca server`. Both of these paired servers were reachable and
`connected = true` before anything below was run.

## orca will not tell you what a paired machine is

three plausible commands all fail to answer the question, and each fails differently:

| command | what actually happens |
| --- | --- |
| `orca host list` | prints `platform unknown` for every paired server |
| `orca environment status --environment <n>` | refuses: `This server is not managed through an orcad SSH deployment.` — headless `orca serve` has no SSH registry |
| `orca environment show --environment <n> --json` | returns the endpoint and pairing metadata; there is **no platform field** at all |

do not guess from the name either. on the machine these notes were taken from, the mac's selector was a
MacBook model number and the windows one was a bare LAN address — neither tells you the OS, and both are
replaced here by `<mac>` / `<windows-station>` because this repository is public. run
`orca environment list` on your own box to see the real values.

## the read that does work

a paired server reports its terminals with their worktree paths, and a path is unambiguous:

```text
orca terminal list --environment <mac> --json
```

```text
"handle": "term_2d4a7fe5-…", "worktreePath": "/Users/<user>/Workspace"
"handle": "term_d2dd9ec7-…", "worktreePath": "C:\\Users\\<user>\\Documents"
```

| path shape | platform |
| --- | --- |
| `/Users/…` | macOS |
| `C:\…` | Windows |
| `/home/…` | Linux |

this is the cheapest reliable fingerprint, and it comes with two bonuses: the `handle` values you need
for everything else, and a `title`/`preview` for each pane — which is how you avoid typing into someone
else's session, see [driving a remote station](30-driving-remotely.md).

````{note}
`terminals[].title` is unreliable as an identity. the mac's own shell prompt reads
`user@mac-station Workspace %`, yet one of its terminals was titled
`user@this-box: ~` because a title is whatever the running program last painted. match on
`handle`, never on `title`.
````

## what each station can build today

measured, not inferred:

- **ubuntu** — `cargo` and `rustc` from rustup live in `~/.cargo/bin`, which is *not* on the PATH of a
  non-login shell, so a scripted build must add it. `cmake`, `go` and `dotnet` are absent; `docker`
  29.7.2 is present. `apt` offers `cmake` 4.3.4, `qt6-base-dev`, `libgtk-4-dev`, `libadwaita-1-dev` and
  `golang-1.27`, and installing them needs the interactive `sudo` this machine refuses to automate.
- **mac** — Swift 6.0.3 (`swiftlang-6.0.3.1.10 clang-1600.0.30.1`) and the Xcode command line tools are
  there, which is everything the SwiftUI client needs. MacPorts is installed, but note that
  `port --version` is not a valid invocation (`Error: global does not accept --version`); use
  `port version`.
- **windows** — winget v1.30.310 and PowerShell 5.1.26100.9818 are present. `dotnet` initially resolved to
  a **runtime with no SDK**, which is a different failure from `dotnet` being missing:

  ```text
  No .NET SDKs were found.
  ```

  `Microsoft.DotNet.SDK.8` was installed during this run, and `dotnet --list-sdks` now reports both
  `8.0.428` and `10.0.404` (`winget list --id` confirms both came from the winget source), so the .NET
  toolchain is not the windows blocker. The repository appeared to be, because an **unauthenticated**
  `git clone` of a private repo died with `Recv failure: Connection was reset` — but `gh auth setup-git`
  made the same clone succeed at once. See
  [the vibe-access run](40-vibe-access-run.md) for the correction and its caveat.

  ````{note}
  Pick the SDK major deliberately: Terminal.Gui ships `net10.0` from 2.1.0 onward (`2.0.0` was the last
  `net8.0`), so a .NET 8 SDK cannot build against a current Terminal.Gui. As of 2026-12-01 the box has
  **both** — `dotnet --list-sdks` returns `8.0.428` and `10.0.404` — because the owner chose to unify the
  .NET clients on net10 rather than pin an old library.
  ````
