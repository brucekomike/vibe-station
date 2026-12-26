# windows self-hosted ci runner

Guide and reproducible scripts for deploying a **separate Windows x64 self-hosted CI runner**
for Qt 6.8.3 (`msvc2022_64`) + OpenSSL 3 + Inno Setup 6 builds across:

- **GitHub Actions** (`actions/runner`): private `Qing-Audio/*` org repos (e.g. `qing-access`),
  plus optional `workflow_dispatch` / release-only builds.
- **GitLab CI** (`gitlab-runner`): `gitlab.motewiki.cn` projects using the `shell` (`pwsh`) executor.

## public vs private repo safety rule

| Repo type | Examples | Recommended runner |
| --- | --- | --- |
| **Private GitHub org repos** | `Qing-Audio/qing-access`, `Qing-Audio/*` | Self-hosted Windows runner (org-level runner group restricted to **private** repos) |
| **Self-hosted GitLab repos** | `gitlab.motewiki.cn/*` | Self-hosted `gitlab-runner` (`shell` + `pwsh`, `concurrent = 1`) |
| **Public GitHub repos (PR / push CI)** | `brucekomike/kore`, `brucekomike/vibe-access-client-qt` | **GitHub-hosted `windows-2022`** (never expose a persistent bare-metal runner to untrusted fork PRs) |

If you ever need self-hosted PR builds on a public repo, run `actions/runner` with `--ephemeral`
inside a **Hyper-V snapshot-reset VM** and enable *"Require approval for all outside collaborators"*.

## four toolchain traps to avoid

These were found directly on the reference Windows 11 workstation (2026-12-27):

1. **OpenSSL 4 vs OpenSSL 3:** `C:\Program Files\OpenSSL-Win64` installs **OpenSSL 4**
   (`libcrypto-4-x64.dll` / `libssl-4-x64.dll`). Qt 6.8.3 expects **OpenSSL 3** at
   `C:\Qt\Tools\OpenSSLv3\Win_x64`. Always pin `OPENSSL_ROOT_DIR=C:\Qt\Tools\OpenSSLv3\Win_x64`
   in the runner `.env` / job config.
2. **VS 2026 vs VS 2022:** When VS Community 2026 (`18.x`) is installed alongside VS 2022 Build
   Tools (`17.x`), CMake's default generator picks VS 2026. Always invoke VS 2022's `vcvars64.bat`
   explicitly before `cmake -G Ninja` (or pass `-G "Visual Studio 17 2022"`).
3. **User-scoped Ninja:** `winget install Ninja-build.Ninja` places `ninja.exe` under the
   installing user's `%LOCALAPPDATA%\Microsoft\WinGet\Links\`, which a dedicated `ci-runner`
   service account cannot access. Copy `ninja.exe` to a machine-wide path (`C:\ci\tools\ninja.exe`).
4. **Missing `pwsh`:** Windows ships PowerShell 5.1 only, while workflows such as
   `kore/.github/workflows/release.yml` require `shell: pwsh` and `gitlab-runner` works best with
   `shell = "pwsh"`. Install PowerShell 7 system-wide via `winget --scope machine`.

## 1. install compiling dependencies

Run [`src/windows/install-windows-ci-deps.ps1`](../../../src/windows/install-windows-ci-deps.ps1)
in an **elevated** PowerShell window on the runner machine. It is idempotent and intentionally leaves
Qt, OpenSSL, and VS 2022 **off** the global `PATH`.

```powershell
# Preview actions without changing the machine
powershell -ExecutionPolicy Bypass -File .\src\windows\install-windows-ci-deps.ps1 -DryRun

# Full install (VS 2022 Build Tools, CMake, machine-wide Ninja, pwsh 7, Inno Setup 6, Python 3.12,
# aqtinstall, Qt 6.8.3 msvc2022_64, OpenSSL 3 win64_x64)
powershell -ExecutionPolicy Bypass -File .\src\windows\install-windows-ci-deps.ps1

# Optional flags: -SkipQt  -SkipOpenSsl  -QtVersion 6.8.3  -QtRoot C:\Qt  -ToolsDir C:\ci\tools
```

## 2. audit and update dependencies

Run [`src/windows/update-windows-ci-deps.ps1`](../../../src/windows/update-windows-ci-deps.ps1)
periodically to check installed versions, catch OpenSSL 4 / VS 2026 traps, upgrade WinGet packages
and `aqtinstall` (without bumping the pinned Qt version), refresh `C:\ci\tools\ninja.exe`, and
reprint the `.env` snippet.

```powershell
# Read-only audit
powershell -ExecutionPolicy Bypass -File .\src\windows\update-windows-ci-deps.ps1 -CheckOnly

# Upgrade WinGet packages + aqtinstall + refresh C:\ci\tools\ninja.exe
powershell -ExecutionPolicy Bypass -File .\src\windows\update-windows-ci-deps.ps1
```

## 3. dual-runner coexistence layout

Run both runners under a dedicated low-privilege local user (e.g. `.\ci-runner`, **not** `SYSTEM`)
with isolated working directories and single-job concurrency:

| Runner | Directory | Work / Build dirs | Labels / Tags | Concurrency |
| --- | --- | --- | --- | --- |
| GitHub Actions (`Qing-Audio`) | `C:\ci\gh-qing-audio` | `_work\` | `self-hosted, Windows, X64, qt68-msvc2022, vs2022, inno6` | 1 job per runner |
| GitLab (`gitlab.motewiki.cn`, `glmw`) | `C:\ci\gl-motewiki` | `builds\`, `cache\` | `windows, x64, msvc2022, qt68, shell` | `concurrent = 1`, `limit = 1` |
| GitLab (`gitlab.ossmedia.cn`, `gloss`) | `C:\ci\gl-ossmedia` | `builds\`, `cache\` | `windows, x64, msvc2022, qt68, shell` | `concurrent = 1`, `limit = 1` |

````{note}
**Proxy bypass (`NO_PROXY`):** On workstations that use a local outbound proxy, add internal GitLab
hosts to `NO_PROXY` in each runner's `.env` / `--env` flags so runner registration, API polling,
and git clone bypass the proxy:

```ini
NO_PROXY=localhost,127.0.0.1,.tjaicc.cn,.ossmedia.cn,.motewiki.cn
```
````

### github actions runner (`C:\ci\gh-qing-audio`)

```powershell
New-Item -ItemType Directory -Force C:\ci\gh-qing-audio
# Extract actions-runner-win-x64-*.zip from https://github.com/actions/runner/releases into C:\ci\gh-qing-audio
cd C:\ci\gh-qing-audio
.\config.cmd --url https://github.com/Qing-Audio --token <ORG_REGISTRATION_TOKEN> `
  --name win11-ci --labels qt68-msvc2022,vs2022,inno6 --work _work `
  --runasservice --windowslogonaccount ".\ci-runner" --windowslogonpassword "<PASSWORD>"
```

Place the pinned environment in `C:\ci\gh-qing-audio\.env` (does not modify global/user `PATH`):

```ini
QT_ROOT=C:\Qt\6.8.3\msvc2022_64
Qt6_DIR=C:\Qt\6.8.3\msvc2022_64\lib\cmake\Qt6
CMAKE_PREFIX_PATH=C:\Qt\6.8.3\msvc2022_64;C:\Qt\Tools\OpenSSLv3\Win_x64
OPENSSL_ROOT_DIR=C:\Qt\Tools\OpenSSLv3\Win_x64
INNO_SETUP_ISCC=C:\Program Files (x86)\Inno Setup 6\ISCC.exe
VS2022_VCVARS=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat
NINJA_EXE=C:\ci\tools\ninja.exe
CMAKE_BUILD_PARALLEL_LEVEL=8
PATH=C:\ci\tools;C:\Program Files\CMake\bin;C:\Program Files\PowerShell\7;C:\Program Files\Git\cmd;C:\windows\system32;C:\windows;C:\windows\System32\Wbem;C:\windows\System32\WindowsPowerShell\v1.0\
```

Skip `aqtinstall` on self-hosted jobs in workflow YAML:

```yaml
- name: Install Qt (hosted only)
  if: ${{ !contains(runner.labels, 'qt68-msvc2022') }}
  uses: jurplel/install-qt-action@v4
  with:
    version: 6.8.3
    arch: win64_msvc2022_64
```

### gitlab runner (`C:\ci\gl-motewiki`)

```powershell
New-Item -ItemType Directory -Force C:\ci\gl-motewiki, C:\ci\gl-motewiki\builds, C:\ci\gl-motewiki\cache
# Place gitlab-runner-windows-amd64.exe at C:\ci\gl-motewiki\gitlab-runner.exe
cd C:\ci\gl-motewiki
.\gitlab-runner.exe register --non-interactive `
  --url "https://gitlab.motewiki.cn/" --token "<RUNNER_AUTH_TOKEN>" `
  --executor "shell" --shell "pwsh" `
  --description "win11-msvc2022-qt68" `
  --builds-dir "C:\ci\gl-motewiki\builds" --cache-dir "C:\ci\gl-motewiki\cache" `
  --env "QT_ROOT=C:\Qt\6.8.3\msvc2022_64" `
  --env "Qt6_DIR=C:\Qt\6.8.3\msvc2022_64\lib\cmake\Qt6" `
  --env "OPENSSL_ROOT_DIR=C:\Qt\Tools\OpenSSLv3\Win_x64" `
  --env "INNO_SETUP_ISCC=C:\Program Files (x86)\Inno Setup 6\ISCC.exe" `
  --env "VS2022_VCVARS=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat" `
  --env "CMAKE_BUILD_PARALLEL_LEVEL=8"
```

Set `concurrent = 1` at the top of `C:\ci\gl-motewiki\config.toml` and `limit = 1` under
`[[runners]]`, then install and start the service:

```powershell
.\gitlab-runner.exe install --user ".\ci-runner" --password "<PASSWORD>"
.\gitlab-runner.exe start
```

### second gitlab runner (`gitlab.ossmedia.cn` / `gloss`, `C:\ci\gl-ossmedia`)

If projects such as `YANG/*` also run CI on `gitlab.ossmedia.cn`, register a second runner entry
with isolated build/cache directories (either a second `[[runners]]` section inside the same
`config.toml` so global `concurrent = 1` serializes both hosts automatically, or a separate
directory/service if you want independent restarts):

```powershell
New-Item -ItemType Directory -Force C:\ci\gl-ossmedia\builds, C:\ci\gl-ossmedia\cache
cd C:\ci\gl-motewiki
.\gitlab-runner.exe register --non-interactive `
  --url "https://gitlab.ossmedia.cn/" --token "<OSSMEDIA_RUNNER_AUTH_TOKEN>" `
  --executor "shell" --shell "pwsh" `
  --description "win11-msvc2022-qt68-ossmedia" `
  --builds-dir "C:\ci\gl-ossmedia\builds" --cache-dir "C:\ci\gl-ossmedia\cache" `
  --env "NO_PROXY=localhost,127.0.0.1,.tjaicc.cn,.ossmedia.cn,.motewiki.cn" `
  --env "QT_ROOT=C:\Qt\6.8.3\msvc2022_64" `
  --env "Qt6_DIR=C:\Qt\6.8.3\msvc2022_64\lib\cmake\Qt6" `
  --env "OPENSSL_ROOT_DIR=C:\Qt\Tools\OpenSSLv3\Win_x64" `
  --env "INNO_SETUP_ISCC=C:\Program Files (x86)\Inno Setup 6\ISCC.exe" `
  --env "VS2022_VCVARS=C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat" `
  --env "CMAKE_BUILD_PARALLEL_LEVEL=8"
```

Keeping both `gitlab.motewiki.cn` and `gitlab.ossmedia.cn` under one `gitlab-runner` service with
`concurrent = 1` guarantees only one heavy MSVC/Qt build runs across both GitLab instances at a
time. Also include `--env "NO_PROXY=localhost,127.0.0.1,.tjaicc.cn,.ossmedia.cn,.motewiki.cn"` on
the `gitlab.motewiki.cn` runner registration if the host sets `HTTP_PROXY`/`HTTPS_PROXY`.

## 4. building with pinned vs 2022 inside ci jobs

Always enter the VS 2022 environment explicitly instead of letting CMake pick VS 2026:

```powershell
cmd /c "`"$env:VS2022_VCVARS`" && cmake -G Ninja -B build -S . -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH=`"$env:QT_ROOT;$env:OPENSSL_ROOT_DIR`" -DOPENSSL_ROOT_DIR=`"$env:OPENSSL_ROOT_DIR`" && cmake --build build"
```

## 5. verifying the runner host

```powershell
# Audit scripts & services
powershell -ExecutionPolicy Bypass -File .\src\windows\update-windows-ci-deps.ps1 -CheckOnly
Get-Service | Where-Object { $_.Name -match 'actions\.runner|gitlab-runner' } | Format-Table Name, Status, StartType
```
