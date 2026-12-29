# git clis

same three tools as the linux station, different plumbing: Git for Windows supplies the shell and
the credential helper itself, **gh** is installed but logged out, and everything that moves commits
goes to the self-hosted GitLab at `gitlab.motewiki.cn`. installation is on this page; the
cross-platform behaviour of `gh` and `glab` — host flags, aliases, the `GITLAB_HOST` trap — lives in
[repo access](../80-tooling/10-repo-access.md).

| tool | version | package | path |
| --- | --- | --- | --- |
| `git` | 2.55.0.windows.3 | winget `Git.Git` | `C:\Program Files\Git\mingw64\bin\git.exe` (Git Bash) / `C:\Program Files\Git\cmd\git.exe` (system `PATH`) |
| `glab` | 1.140.0 | winget `GLab.GLab` | `C:\Users\brucekomike\AppData\Local\Programs\glab\glab.exe` |
| `gh` | 2.103.3 | winget `GitHub.cli` | `C:\Program Files\GitHub CLI` |

## what Git for Windows drags in

Git Bash is the working shell on this box, and it brings its own coreutils, curl and openssh — none
of which are the system copies:

```bash
curl --version | head -1; tar --version | head -1; command -v ssh; ssh -V
```

```text
curl 8.21.0 (x86_64-w64-mingw32) libcurl/8.21.0 Schannel zlib/1.3.2 brotli/1.2.0 zstd/1.5.7 libidn2/2.3.8 libpsl/0.21.5 libssh2/1.11.1 WinLDAP
tar (GNU tar) 1.35
/usr/bin/ssh
OpenSSH_10.3p1, OpenSSL 3.5.7 9 Jun 2026
```

```bash
cmd //c "where ssh.exe"
```

```text
C:\Program Files\Git\usr\bin\ssh.exe
C:\Windows\System32\OpenSSH\ssh.exe
```

````{note}
Two `ssh.exe` on this machine, Git's first. `known_hosts`, the agent and the crypto defaults are
therefore Git for Windows' — the OpenSSH feature shipped in `System32` is not what a key test here
is exercising. Same story for curl: the mingw build talks to Windows' Schannel, so a TLS failure
here is not an OpenSSL problem, and that build reads `http_proxy` / `NO_PROXY`, not the WinINet
system proxy, unless `-x` is passed or the environment is set.
````

missing, in case a linux script assumes them: `jq`, `rsync` (so `bin/build-docs.sh` cannot deploy
from here), and `ripgrep` — the `rg` in an agent shell is an alias to the editor's bundled copy, not
a system binary.

## three config levels, one of them is not yours

```bash
git config --list --show-origin | grep -iE 'credential|autocrlf|core\.|user\.'
```

```text
file:C:/Program Files/Git/etc/gitconfig	core.autocrlf=true
file:C:/Program Files/Git/etc/gitconfig	core.fscache=true
file:C:/Program Files/Git/etc/gitconfig	core.symlinks=false
file:C:/Program Files/Git/etc/gitconfig	credential.helper=manager
file:C:/Program Files/Git/etc/gitconfig	credential.https://dev.azure.com.usehttppath=true
file:C:/Users/brucekomike/.gitconfig	user.name=brucekomike
file:C:/Users/brucekomike/.gitconfig	user.email=brucekomike@stud.tjut.edu.cn
file:C:/Users/brucekomike/.gitconfig	credential.http://127.0.0.1:59004.provider=generic
file:.git/config	core.repositoryformatversion=0
file:.git/config	core.filemode=false
file:.git/config	core.bare=false
file:.git/config	core.logallrefupdates=true
file:.git/config	core.symlinks=false
file:.git/config	core.ignorecase=true
```

the first five lines come from Git for Windows' **system** file, not from the user: the user config
on this box holds three entries, two of them the identity. The last group is `.git/config` —
`core.filemode=false`, `core.ignorecase=true` and `core.symlinks=false` are properties of the
filesystem the clone landed on, written by `git clone` itself.

## autocrlf versus .gitattributes

`core.autocrlf=true` lives in that system file, so it applies to every repo on the machine,
including this one — and this repo declares its own policy in `.gitattributes`:

```bash
git check-attr text eol -- README.md docs/make.bat
```

```text
README.md: text: auto
README.md: eol: unspecified
docs/make.bat: text: set
docs/make.bat: eol: crlf
```

````{note}
An explicit attribute wins over `core.autocrlf`. With `text=auto` the check-in side always
normalizes to **LF**, and the checkout side uses native endings, so a fresh clone on this machine
has CRLF in the worktree and LF in the object store, and `git status` is clean anyway:

```bash
git status --short        # empty on a clean clone, despite the CR bytes in the worktree
```

New files this section added therefore land as LF blobs, and `docs/make.bat` is the one file the
repo forces to CRLF in both places.
````

````{warning}
That symmetry is the thing to re-check before every commit here. If `git status --short` lists
files nobody edited, line-ending renormalization is in progress — usually because someone saved a
file whose type `text=auto` now classifies differently. Stage nothing, and look at
`git diff --stat` before touching anything.
````

## credentials: one helper for the whole machine

Git for Windows installs **Git Credential Manager** as the system helper, and that single line does
all the work:

```bash
printf 'protocol=https\nhost=gitlab.motewiki.cn\n\n' | git credential fill |
  sed -E 's/^(username|password)=.*/\1=<present>/'
```

```text
protocol=https
host=gitlab.motewiki.cn
username=<present>
password=<present>
```

no prompt, in a non-interactive shell — which is exactly what an agent or a CI step needs. The
stored targets show up in Credential Manager (run `cmdkey` through `cmd //c "…"`; passing
`/list` directly from Git Bash gets the switch rewritten into a path):

```bash
cmd //c "cmdkey /list" | grep -ai gitlab
```

```text
Target: LegacyGeneric:target=git:https://gitlab.motewiki.cn
Target: LegacyGeneric:target=glab:gitlab.motewiki.cn:token:
```

the first is GCM's git credential, the second is glab's API token; both are for motewiki, and both
were written by `glab auth login --hostname gitlab.motewiki.cn`.

````{warning}
Unlike the [ubuntu station](../00-ubuntu/40-git-cli.md), there is **no**
`credential.https://gitlab.motewiki.cn.helper=!/usr/bin/glab auth git-credential` line here, and no
github helper at all. The helper list is one entry (`manager`), so a per-host helper can only
*append* to it — if a future `glab auth login` registers one, the empty-value reset trick from the
common page still applies, but nothing on this box needs it today.
````

`credential.http://127.0.0.1:59004.provider=generic` in the user config belongs to local tooling
that authenticates against a loopback service; `git` never uses it for a remote.

## gh is installed and logged out

```bash
gh auth status
```

```text
You are not logged into any GitHub hosts. To log in, run: gh auth login
```

`gh` 2.103.3 is present for reading github.com in an emergency, but there is no token on this
machine, so any script that expects `gh` to supply git credentials here will fail on the first
call. github work happens on the ubuntu station.

## glab on windows

config is **not** in `~/.config/glab-cli` — the windows location is per-user app data:

```bash
ls "$HOME/AppData/Local/glab-cli/"
```

```text
aliases.yml  config.lock  config.yml
```

```bash
glab auth status
```

```text
gitlab.com
  x gitlab.com: API call failed: GET https://gitlab.com/api/v4/user: 401 Unauthorized
  ✓ Git operations for gitlab.com configured to use ssh protocol.
  ✓ REST API Endpoint: https://gitlab.com/api/v4/
gitlab.motewiki.cn
  ✓ Logged in to gitlab.motewiki.cn as brucekomike (keyring)
  ✓ Git operations for gitlab.motewiki.cn configured to use https protocol.
  ✓ API calls for gitlab.motewiki.cn are made over https protocol.
  ✓ Token found in operating system keyring: **************************

  ERROR
  x could not authenticate to one or more of the configured GitLab instances.
```

````{warning}
The `ERROR` block and the failed `gitlab.com` entry are the *default* host still being configured
with no token on this box. motewiki is fine, and this repo can be cloned and pushed from it. Read
`glab auth status` per instance, and check its exit code separately before concluding glab is
broken:

```bash
glab auth status --hostname gitlab.motewiki.cn; echo "rc=$?"
```

that prints the motewiki block alone — six lines, token in keyring, https for both git and api —
and exits `0`.

The `config.yml` `600` permission check from the common page is meaningless here — that file is
protected by NTFS ACLs, not mode bits — and `check_update: true` is what prints the
`A new version of glab is available` banner after ordinary commands.
````

```bash
glab config get host        # gitlab.com — the built-in default, not motewiki
```

so the wrapper in `~/.bashrc` is what pins Git Bash to the hub:

```bash
glmw() { GITLAB_HOST="gitlab.motewiki.cn" glab "$@"; }
```

In **Windows PowerShell 5.1**, `$PROFILE` (`~\Documents\WindowsPowerShell\Microsoft.PowerShell_profile.ps1`)
defines per-host wrapper functions that temporarily override `$env:GITLAB_HOST` and restore it in a
`finally` block:

```powershell
$GlabExe = if (Get-Command glab -CommandType Application -ErrorAction SilentlyContinue) {
    (Get-Command glab -CommandType Application).Source
} else {
    "$env:LOCALAPPDATA\Programs\glab\glab.exe"
}

function glaicc {
    $prev = $env:GITLAB_HOST
    $env:GITLAB_HOST = 'gitlab.tjaicc.cn'
    try { & $GlabExe @args } finally {
        if ($null -eq $prev) { Remove-Item Env:GITLAB_HOST -ErrorAction SilentlyContinue } else { $env:GITLAB_HOST = $prev }
    }
}

function gloss {
    $prev = $env:GITLAB_HOST
    $env:GITLAB_HOST = 'gitlab.ossmedia.cn'
    try { & $GlabExe @args } finally {
        if ($null -eq $prev) { Remove-Item Env:GITLAB_HOST -ErrorAction SilentlyContinue } else { $env:GITLAB_HOST = $prev }
    }
}

function glmw {
    $prev = $env:GITLAB_HOST
    $env:GITLAB_HOST = 'gitlab.motewiki.cn'
    try { & $GlabExe @args } finally {
        if ($null -eq $prev) { Remove-Item Env:GITLAB_HOST -ErrorAction SilentlyContinue } else { $env:GITLAB_HOST = $prev }
    }
}
```

### common `glab` commands on windows

```powershell
# Verify auth for one host (exit code 0 even when gitlab.com is unauthenticated)
glmw auth status --hostname gitlab.motewiki.cn

# In non-interactive shells or agent sessions where $PROFILE is not loaded, set GITLAB_HOST explicitly
$env:GITLAB_HOST = 'gitlab.motewiki.cn'
glab api user

# Create a private project under the authenticated user (no README so local main pushes cleanly)
glmw api projects -X POST -f name=my-repo -f path=my-repo -f visibility=private -f initialize_with_readme=false
```

````{note}
Two Windows PowerShell 5.1 quirks to keep in mind when scripting `glab`:

1. **stderr appears as a `NativeCommandError`** when redirecting `2>&1`. Messages such as
   `To https://gitlab.motewiki.cn/...` or the `auth status` host header still succeed — check
   `$LASTEXITCODE`, not whether PowerShell rendered red output.
2. **UTF-8 BOM when piping JSON to Python.** PowerShell 5.1 can prepend a BOM when passing stdout
   across a native pipe; decode with `utf-8-sig` (or save with `-Encoding utf8` / query from Git Bash)
   to avoid `JSONDecodeError: Unexpected UTF-8 BOM`.
````

with the same interactive-shell caveat as everywhere else — see [base system](10-base.md).

## outbound: the hub is direct, github is not

`gitlab.motewiki.cn` resolves to a public address (`115.190.188.210`) and answers in a quarter
second with no proxy involved at all. github.com answers too — it is not blocked — but it is slow
and intermittent, and the proxy does not fix it. Measured on this station, single requests:

| target | route | result | total |
| --- | --- | --- | --- |
| `github.com/brucekomike/vibe-station` | direct | `200` | 6.4 s (ttfb 3.4 s) |
| `github.com/brucekomike/vibe-station` | via `127.0.0.1:7897` | `200` | 9.2 s (ttfb 2.8 s) |
| `api.github.com/zen` | direct | `200` | 0.4 s |
| `api.github.com/zen` | via `127.0.0.1:7897`, three tries | `200`, `200`, `000` | 1.4 s, 0.9 s, then no response in 6 s |
| `gitlab.motewiki.cn/brucekomike/vibe-station` | direct | `302` | 0.27 s |

so the small API endpoint is fine either way, the HTML pages are the slow ones, and a proxied
github request fails outright roughly one time in three.

````{warning}
the rule this repo follows on this machine: **clone and push through motewiki only**, and do not
add a `github` remote. The proxy does not help github from here, so a stalled `git clone` off
github.com is not a network outage to wait out — switch the remote. pip and npm show the same
shape: a venv install of this repo's docs requirements survived only because pip retried past
`Read timed out … pypi.org … (read timeout=15)` warnings.
````

## proxy.sh

`src/windows/proxy.sh` is the same four-export wrapper the linux station uses, with the port read
out of the Windows system proxy instead of hard-coded:

````{literalinclude} ../../../src/windows/proxy.sh
:language: bash
````

```bash
source src/windows/proxy.sh
```

```text
proxy: 127.0.0.1:7897 OK (self-hosted GitLab bypassed)
```

````{warning}
the probe is `curl https://api.github.com/zen` through the proxy, so the script can print
`proxy: 127.0.0.1:7897 configured but not reachable` while the tunnel is healthy — github is the
flaky part, as the table above shows. Confirm the listener itself instead when that line appears:

```bash
curl -sS -o /dev/null -w '%{http_code}\n' -x http://127.0.0.1:7897 https://www.google.com/generate_204
```

```text
204
```
````

what the child processes see, and how curl routes after it:

```bash
env | grep -iE '^(HTTP_PROXY|HTTPS_PROXY|ALL_PROXY|NO_PROXY)=' | sort
curl -sS -o /dev/null -v https://gitlab.motewiki.cn/ 2>&1 | grep -aE 'no_proxy|Trying'
```

```text
ALL_PROXY=http://127.0.0.1:7897
HTTPS_PROXY=http://127.0.0.1:7897
HTTP_PROXY=http://127.0.0.1:7897
NO_PROXY=localhost,127.0.0.1,.motewiki.cn
no_proxy=localhost,127.0.0.1,.motewiki.cn
* Uses proxy env variable no_proxy == 'localhost,127.0.0.1,.motewiki.cn'
*   Trying 115.190.188.210:443...
```

````{note}
Both cases of the variable are exported, and `no_proxy` is a **separate statement** after
`NO_PROXY=` — in a single `export A=x a="$A"` on this machine an inherited lowercase `no_proxy`
keeps its old value, and curl then sends the GitLab through the tunnel. That inherited list
(`localhost,.localhost,127.0.0.1,…`) is present in agent shells here, so the trap is live rather
than theoretical. `powershell.exe` output also arrives with CRLF endings: pipe it through
`tr -d '\r'` before grepping or comparing.
````

the listener is `Clash Verge` 2.5.10 (mihomo) on the system proxy port:

```bash
powershell.exe -NoProfile -Command "(Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings') | Select-Object ProxyEnable,ProxyServer,NoProxyFor | Format-List"
```

```text
ProxyEnable : 1
ProxyServer : 127.0.0.1:7897
NoProxyFor  :
```

````{note}
`NoProxyFor` is **empty** in the Windows setting. Anything that reads the system proxy directly —
.NET/WinINet consumers, a browser — has no bypass list at all and will send the GitLab through the
tunnel. The `.motewiki.cn` exclusion only exists for processes that inherit this script's
environment, which is why it is exported rather than configured.
````
