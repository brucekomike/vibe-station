# windows

the tool chain of the win8910 platform: one **Dell XPS 8910** desktop running **Windows 11 Pro
25H2**, used as the JUCE / Kontakt-replication build box and, since this section, as a docs authoring
host too. It is the only machine in this repo that has no github access worth scripting and no
POSIX userland to lean on.

everything is acquired through **winget**, with chocolatey kept for one package it already owns, and
the day-to-day shell is **Git Bash** rather than PowerShell. the chain is deliberately wide at the
bottom and thin on top — no WSL, no containers, no CI runner:

| location | holds |
| --- | --- |
| `C:\Program Files\Git` | the working shell, `git`, and its own curl / ssh / coreutils |
| `%LOCALAPPDATA%\Microsoft\WinGet\Packages` | portable winget tools — CMake, Ninja, nano — under version-stamped directories |
| `C:\Program Files\Microsoft Visual Studio\18` | the only compiler that is used, and it is not on `PATH` |
| `C:\JUCE` | the JUCE 9.0.5 framework tree, shared by every plugin project |
| `src/windows/` | this section's own scripts: proxy wrapper, MSVC launcher, verification pass |

## at a glance

versions below were read off the machine on **2026-11-24**.

| layer | tool | version | installed from | page |
| --- | --- | --- | --- | --- |
| base | Windows | 11 Pro, build 26200.9974 (25H2) | — | [base system](10-base.md) |
| base | Git Bash | bash 5.3.15 / msys 3.6.9 | winget `Git.Git` | [base system](10-base.md) |
| base | PowerShell | 5.1.26100.9818 (no pwsh 7) | in the box | [base system](10-base.md) |
| build | CMake | 4.4.4 | winget `Kitware.CMake` | [build toolchain](20-build-toolchain.md) |
| build | Ninja | 1.13.2 | winget `Ninja-build.Ninja` | [build toolchain](20-build-toolchain.md) |
| build | MSVC toolset | 14.51.36231 (`cl` 19.51.36260) | VS Community 2026 | [build toolchain](20-build-toolchain.md) |
| build | Windows SDK | 10.0.26100.0 | with VS 2026 | [build toolchain](20-build-toolchain.md) |
| pkg | winget | v1.30.310 | App Installer | [package acquisition](30-winget.md) |
| pkg | chocolatey | 2.7.3 | pre-existing | [package acquisition](30-winget.md) |
| pkg | node | v24.19.0 | **choco** `nodejs.install` | [package acquisition](30-winget.md) |
| git | git | 2.55.0.windows.3 | winget `Git.Git` | [git clis](40-git-cli.md) |
| git | glab | 1.140.0 | winget `GLab.GLab` | [git clis](40-git-cli.md) |
| git | gh | 2.103.3 — logged out | winget `GitHub.cli` | [git clis](40-git-cli.md) |
| network | proxy | `127.0.0.1:7897` (Clash Verge 2.5.10) | system proxy | [git clis](40-git-cli.md) |
| docs | Python | 3.12.10 | winget `Python.Python.3.12` | [docs build chain](50-docs-build.md) |
| docs | Sphinx / furo | 9.1.1 / 2025.12.19 | pip, global | [docs build chain](50-docs-build.md) |
| cad | FreeCAD / freecad-mcp | 1.1.1 / 0.1.34 | winget / `uvx` + addon | [freecad mcp](70-freecad-mcp.md) |
| app | Gemini Desktop | 1.29.2 | `%LOCALAPPDATA%\Google\Gemini` | [gemini desktop proxy](80-gemini-proxy.md) |
| agent | antigravity-orchestrator | 1.0.0 (`better-sqlite3` 13.2.0) | `git clone` + npm | [antigravity orchestrator](95-antigravity-orchestrator.md) |

## re-reading the whole table

one pass prints everything the table claims, in the order the pages introduce it. the script lives in
`src/windows/` so it can be run verbatim instead of retyped:

````{literalinclude} ../../../src/windows/verify-toolchain.sh
:language: bash
````

```bash
bash src/windows/verify-toolchain.sh
```

```text
== os and hardware ==
caption      : Microsoft Windows 11 Pro
version      : 10.0.26200.9974
displayVer   : 25H2
hostname     : WIN-8910  (Dell Inc. XPS 8910)
cpu          : Intel(R) Core(TM) i7-6700 CPU @ 3.40GHz
logical      : 8
ram_gb       : 31.9
longPaths    : 0
psVersion    : 5.1.26100.9818
thisTokenAdm : False

== build toolchain (outside cmd) ==
cmake version 4.4.4
1.13.2
vcvars : /c/Program Files/Microsoft Visual Studio/18/Community/VC/Auxiliary/Build/vcvars64.bat

== msvc toolset (inside cmd) ==
VCToolsVersion=14.51.36231
WindowsSdkVersion=10.0.26100.0\
Microsoft (R) C/C++ Optimizing Compiler Version 19.51.36260 for x64

== outbound proxy ==
ProxyEnable : 1
ProxyServer : 127.0.0.1:7897
NoProxyFor  : []
listening   : True
```

````{note}
The `msvc toolset` block is the only part of this section that costs a shell start: it has to run
inside `cmd` after `vcvars64.bat`, because none of those values exist in a bash environment. The
trailing backslash on `WindowsSdkVersion` is what the batch variable actually expands to, not a
typo — see [build toolchain](20-build-toolchain.md).

`thisTokenAdm : False` in a shell the user owns is the normal state here: the account is an
administrator, and the token is filtered until something is elevated — see
[base system](10-base.md).
````

## line endings, because this repo has both

`core.autocrlf=true` is set machine-wide and `.gitattributes` says `* text=auto`, so a fresh clone on
this box puts **CRLF in the worktree and LF in the object store** — including for the scripts above.
Checked out that way and re-run, they still behave:

```bash
file src/windows/proxy.sh
bash -c 'source src/windows/proxy.sh >/dev/null; printf "%s" "$NO_PROXY" | od -c | tail -2'
```

```text
src/windows/proxy.sh: Bourne-Again shell script, Unicode text, UTF-8 text executable, with CRLF line terminators
0000020   0   .   1   ,   .   m   o   t   e   w   i   k   i   .   c   n
0000040
```

MSYS bash drops the CR while reading a script, so nothing exported carries it and the `.bat`
`run_in_msvc` writes is generated with explicit `\r\n` anyway. There is **no** `*.sh text eol=lf`
attribute in this repo, which is why the worktree looks like this at all: the blobs are LF, so a
station that leaves `autocrlf` alone checks the same commit out with LF files. Nothing in
`src/windows/` depends on byte-exact stdin, and the commands above were re-run from a CRLF clone
before being written down.

## what this station is not

github is throttled from this network and deliberately not a sync target; the hub is
`gitlab.motewiki.cn` over HTTPS with Git Credential Manager, and there is **no** WSL behind
`wsl.exe`, no containers, no `make`, no `rsync`, and no `python3` beyond the Store stub — which is
precisely what the repo's own `bin/` scripts assume; `jq` is missing too. the platform pages for the
other machines carry the workflows that need
them — [ubuntu](../00-ubuntu/index.md) for the authoring and agent chain,
[common](../80-tooling/index.md) for the cross-platform parts of repo access.

```{toctree}
:hidden:
:maxdepth: 2
10-base
20-build-toolchain
30-winget
40-git-cli
50-docs-build
60-agent-skills
70-freecad-mcp
80-gemini-proxy
90-windows-ci-runner
95-antigravity-orchestrator
```
