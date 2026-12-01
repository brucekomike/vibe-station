---
name: workflow-read
description: Read, search, and verify workstation toolchain workflows in vibe-station. Use when asked how tools are installed, where they live, how to reproduce an environment, or how to prove a toolchain works on Ubuntu, macOS, or Windows.
---

# Workflow Read

Inspect and read workstation toolchain workflows documented in `vibe-station`.
The repository records:
- What is installed on each platform
- Where configuration and binaries live
- How they got there (reproducible baseline)
- How to prove the toolchain still works (inspection commands)

## Platform Map

| Platform | Docs Path | Key Topics |
| --- | --- | --- |
| Apple Silicon macOS | `docs/source/50-macos/` | Base system, Homebrew, dev tools (Bash, CMake, Ninja, Node, Python, Qt6), Git CLIs |
| Intel macOS (Legacy) | `docs/source/51-macos-legacy/` | MacPorts base, ports list, docs build chain, Git CLIs |
| Ubuntu | `docs/source/00-ubuntu/` | Base system, agent CLIs, agent skills, Git CLIs, docs build, network/infra |
| Windows | `docs/source/40-windows/` | Base, MSVC build toolchain, Winget, Git CLIs, docs build |
| Common (All) | `docs/source/90-common/` | Git host access (`gh`/`glab`), app delivery / practical DevOps |

## Usage

Resolve the skill directory and execute the bundled reader script:

```bash
# List all documented workflows and layers
python3 <skill-dir>/scripts/workflow_read.py --list

# Search across all platform docs for a specific tool or keyword
python3 <skill-dir>/scripts/workflow_read.py --search <tool-or-keyword>

# Read the full documentation for a platform or layer
python3 <skill-dir>/scripts/workflow_read.py --platform macos --layer dev-tools
python3 <skill-dir>/scripts/workflow_read.py --platform ubuntu --layer agent-skills
python3 <skill-dir>/scripts/workflow_read.py --platform common --layer repo-access

# Run the live verification/inspection commands for the current platform
python3 <skill-dir>/scripts/workflow_read.py --verify macos
```

## Workflow Verification

When checking whether a workstation's current state conforms to documentation:
1. Locate the relevant platform layer using `--search` or `--list`.
2. Review the baseline packages in `src/<platform>/` (e.g. `src/macos/Brewfile`, `src/windows/packages.txt`).
3. Run the live verification check with `--verify <platform>` to execute the inspection commands from the documentation and compare live versions against the documented table.
