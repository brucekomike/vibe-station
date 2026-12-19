# agent skills

how the cross-agent skill bundle (`bk-skills`) and this repo's own workflow skills are installed and
verified on Windows using **Git Bash**, without `gh` CLI or WSL.

## layout and directories

local checkouts live under the workspace root:

| item | Windows path | Git Bash path |
| --- | --- | --- |
| `bk-skills` parent folder | `C:\Users\brucekomike\Documents\Workspace\bk-skills\` | `~/Documents/Workspace/bk-skills/` |
| `bk-skills` checkout | `C:\Users\brucekomike\Documents\Workspace\bk-skills\bk-skills\` | `~/Documents/Workspace/bk-skills/bk-skills/` |
| `vibe-station` checkout | `C:\Users\brucekomike\Documents\Workspace\vibe-station\` | `~/Documents/Workspace/vibe-station/` |

The nested `bk-skills\bk-skills\` layout reserves the parent `bk-skills\` folder for sibling skill
repositories listed in `manifest.tsv`, matching the Ubuntu convention (`~/Workspace/bk-skills/bk-skills`).

Installed skills live in three user-wide directories plus the shared config loader:

| path | layout on Windows | read by |
| --- | --- | --- |
| `~/.agents/skills/` | canonical copies | qwen-code, opencode, other agent-skills clients |
| `~/.claude/skills/` | copied directories (see note) | claude code |
| `~/.qwen/skills/` | copied directories (see note) | qwen-code |
| `~/.config/skill-config/loader.sh` | checksum-verified helper | skills that resolve workspace profiles |

````{note}
Under default Git Bash on Windows (without `MSYS=winsymlinks:nativestrict`), `ln -s` produces
**copied directories** (`drwxr-xr-x`) rather than symbolic links. Updating a skill in
`~/.agents/skills/` alone will not update `~/.claude/skills/` or `~/.qwen/skills/`; always re-run
the installer scripts to refresh all three locations.
````

## shell and proxy prerequisites

From PowerShell, `bash` on `PATH` may resolve to the WindowsApps WSL stub
(`%LOCALAPPDATA%\Microsoft\WindowsApps\bash.exe`). Invoke Git Bash explicitly:

```powershell
& 'C:\Program Files\Git\bin\bash.exe' -c "bash --version | head -n 1"
```

When GitHub requires a local proxy, set it per shell session (e.g., port `7890` on this host;
`win8910` uses `7897` — see [git clis](40-git-cli.md)):

```powershell
$env:HTTP_PROXY  = "http://127.0.0.1:7890"
$env:HTTPS_PROXY = "http://127.0.0.1:7890"
```

Clone both repositories into the workspace layout:

```powershell
New-Item -ItemType Directory -Force -Path "$HOME\Documents\Workspace\bk-skills" | Out-Null
git clone https://github.com/brucekomike/bk-skills.git "$HOME\Documents\Workspace\bk-skills\bk-skills"
git clone https://github.com/brucekomike/vibe-station.git "$HOME\Documents\Workspace\vibe-station"
```

## install bk-skills bundle

When `gh` CLI is not installed, `scripts/install-bundle.sh --latest` cannot download from GitHub
releases. Fetch the rolling `latest` tarball and its `.sha256` file with `curl.exe` instead, then
verify and install via Git Bash:

```powershell
$dir = "$HOME\Documents\Workspace\bk-skills\bk-skills\dist"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
curl.exe -x http://127.0.0.1:7890 -fSL -o "$dir\bk-skills-latest.tar.gz" `
  'https://github.com/brucekomike/bk-skills/releases/download/latest/bk-skills-latest.tar.gz'
curl.exe -x http://127.0.0.1:7890 -fSL -o "$dir\bk-skills-latest.tar.gz.sha256" `
  'https://github.com/brucekomike/bk-skills/releases/download/latest/bk-skills-latest.tar.gz.sha256'
```

Verify the digest and run the bundle installer inside Git Bash:

```bash
cd ~/Documents/Workspace/bk-skills/bk-skills/dist
sha256sum -c bk-skills-latest.tar.gz.sha256
bash ../scripts/install-bundle.sh ./bk-skills-latest.tar.gz
```

The installer verifies `skill-config/loader.sha256`, places `loader.sh` at
`~/.config/skill-config/loader.sh`, installs all bundled skills to `~/.agents/skills/`, and
populates `~/.claude/skills/` and `~/.qwen/skills/`.

Skills installed from the `bk-skills-latest` bundle (14 total):
- `collective` (`collective-skill`, `master`)
- `config-strap` (in-tree native, `main`)
- `deck` (`deck-skill`, `main`)
- `git-policy` (`git-policy-skill`, `main`)
- `memory-offload` (`memory-offload-skill`, `main`)
- `mission-kickoff` (`mission-kickoff-skill`, `main`)
- `repo-sanitize` (`repo-sanitize-skill`, `main`)
- `wiki-category`, `wiki-edit`, `wiki-plan`, `wiki-read`, `wiki-search` (`mw-skills`, `main`)
- `workspace-clean` (`workspace-clean-skill`, `main`)
- `workspace-qa` (`workspace-qa-skill`, `main`)

## install vibe-station workflow skills

Run the repository's skill installer inside Git Bash:

```bash
cd ~/Documents/Workspace/vibe-station
bash ./bin/install-skills.sh
```

This installs `workflow-doc` and `workflow-read` into `~/.agents/skills/` and mirrors them into
`~/.claude/skills/` and `~/.qwen/skills/`.

## verify the installation

Run this check inside Git Bash (verified on 2026-12-20 with Git Bash 5.3.15 and git 2.56.0.windows.4):

```bash
find ~/.agents/skills -mindepth 2 -maxdepth 2 -name SKILL.md -print | sort
ls -ld ~/.claude/skills/deck ~/.qwen/skills/deck ~/.claude/skills/workflow-read ~/.qwen/skills/workflow-read
test -f ~/.config/skill-config/loader.sh && echo 'shared loader: ok'
```

Expected: 16 `SKILL.md` paths under `~/.agents/skills/`, matching directories in
`~/.claude/skills/` and `~/.qwen/skills/`, and `shared loader: ok`.
