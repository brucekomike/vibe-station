---
name: workflow-read
description: Read, search, and verify workstation toolchain workflows in vibe-station. Use when asked how tools are installed, where they live, how to reproduce an environment, or how to prove a toolchain works on Ubuntu, macOS, or Windows.
compatibility: Requires Python 3. Works with Google Antigravity, Gemini CLI, Claude Code, Qwen Code, and other Agent Skills clients.
---

# Workflow Read

Inspect and read workstation toolchain workflows documented in `vibe-station`.
The repository records:
- What is installed on each platform
- Where configuration and binaries live
- How they got there (reproducible baseline)
- How to prove the toolchain still works (inspection commands)

## Section Map

### Setups (00–49)

| Section | Docs Path | Key Topics |
| --- | --- | --- |
| Ubuntu | `docs/source/00-ubuntu/` | Base system, agent CLIs, agent skills, Git CLIs, docs build, PDF/LaTeX, infra/network, Qt 6 CMake, local LLM |
| Windows | `docs/source/10-windows/` | Base, MSVC build toolchain, Winget, Git CLIs, docs build |
| Apple Silicon macOS | `docs/source/20-macos/` | Base system, Homebrew, dev tools, Git CLIs, installed inventory |
| Intel macOS (Legacy) | `docs/source/21-macos-legacy/` | MacPorts base, ports list, docs build chain, Git CLIs |

### Workflows and Guidance (50–99)

| Section | Docs Path | Key Topics |
| --- | --- | --- |
| Development | `docs/source/50-development/` | New repo, push verification, sync/rebase, Qt 6, git parameters, Rails, JUCE |
| Delivery | `docs/source/60-delivery/` | App delivery / practical DevOps |
| Agent Dev | `docs/source/70-agent-dev/` | Three stations, build matrix, remote driving, vibe-access run |
| Tooling | `docs/source/80-tooling/` | Git host access (`gh`/`glab`), workflow skills, Playwright |
| Guidance | `docs/source/90-guidance/` | Development principles, vendor repo policy |

## Usage

Resolve `<skill-dir>` from the directory containing this `SKILL.md` and run the bundled reader script [workflow_read.py](./scripts/workflow_read.py). Set `VIBE_STATION_ROOT` or pass `--root <path>` if your checkout is not the current directory or `~/Workspace/vibe-station`.

```bash
# List all documented workflows and layers
python3 <skill-dir>/scripts/workflow_read.py --list

# Search across all docs for a specific tool or keyword
python3 <skill-dir>/scripts/workflow_read.py --search <tool-or-keyword>

# Read the full documentation for a platform or workflow layer
python3 <skill-dir>/scripts/workflow_read.py --platform macos --layer dev-tools
python3 <skill-dir>/scripts/workflow_read.py --platform ubuntu --layer agent-skills
python3 <skill-dir>/scripts/workflow_read.py --platform tooling --layer repo-access

# Run the live verification/inspection commands for the current platform
python3 <skill-dir>/scripts/workflow_read.py --verify macos
```

## Workflow Verification

When checking whether a workstation's current state conforms to documentation:
1. Locate the relevant platform layer using `--search` or `--list`.
2. Review the baseline packages in `src/<platform>/` (e.g. `src/macos/Brewfile`, `src/windows/packages.txt`).
3. Run the live verification check with `--verify <platform>` to execute the inspection commands from the documentation and compare live versions against the documented table.
