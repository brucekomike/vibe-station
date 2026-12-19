---
name: workflow-doc
description: Document, update, or structure toolchain workflows and environment recipes in vibe-station. Use when asked to document a new tool, record setup instructions, update Brewfile/packages baselines, or add a platform section to vibe-station.
compatibility: Requires Python 3 and Sphinx (in a virtualenv or on PATH) for --check. Works with Google Antigravity, Gemini CLI, Claude Code, Qwen Code, and other Agent Skills clients.
---

# Workflow Doc

Document toolchains and reproducible environments in `vibe-station`.

Every page in `vibe-station` answers four questions:
1. **What is installed?** (Tool name and version)
2. **Where does it live?** (Prefix, binary path, config path)
3. **How did it get there?** (Reproducible package baseline or setup script)
4. **How do we prove it still works?** (Inspection commands)

## Authoring Standards

Follow these conventions when adding or updating toolchain documentation:

### 1. Structure

Each section folder lives under `docs/source/`:

Setups (`00–49`):
- `00-ubuntu/`: Ubuntu Linux
- `10-windows/`: Windows 11 + MSVC + Winget
- `20-macos/`: Apple Silicon macOS + Homebrew
- `21-macos-legacy/`: Intel macOS + MacPorts

Workflows and guidance (`50–99`):
- `50-development/`: Repository lifecycle and native/framework development workflows
- `60-delivery/`: CI/CD, releases, deployment, and operations/SRE
- `70-agent-dev/`: Multi-station agent-driven development
- `80-tooling/`: Cross-platform tool workflows (`gh`/`glab`, workflow skills, Playwright)
- `90-guidance/`: Development principles and vendor repo policy

### 2. Separating Scripts from Prose

- **Never** write multi-step, fragile shell scripts directly in markdown prose.
- Store executable setup scripts, package lists, and baselines in `src/<platform>/`:
  - `src/macos/Brewfile` for Homebrew formulae.
  - `src/windows/packages.txt` for Winget packages.
  - `src/macos-legacy/*.sh` for MacPorts setup scripts.
  - `src/common/` for shared cross-platform baselines (`gitignore`, `gitattributes`).
- In markdown, embed scripts using Sphinx's `{literalinclude}` or reference them directly.

### 3. Layer Page Pattern

Every toolchain layer page should contain:
- `# title` and a brief elevator pitch.
- Summary table:
  ```markdown
  | tool | version | source | use |
  | --- | --- | --- | --- |
  | ToolName | 1.2.3 | Homebrew / apt / winget | Practical role in workstation |
  ```
- Practical setup instructions (virtual environments, project config).
- `## inspect versions and paths` section with single-line, non-interactive commands.

### 4. Wire the Table of Contents

- If creating a new page, add its filename stem to the `toctree` block in that section's `index.md`.
- Update the section summary table in `index.md`.

## Bundled Helpers

Resolve `<skill-dir>` from the directory containing this `SKILL.md` and run [workflow_doc.py](./scripts/workflow_doc.py). Set `VIBE_STATION_ROOT` or pass `--root <path>` if invoking from outside `vibe-station`.

```bash
# Validate documentation build and toctree consistency
python3 <skill-dir>/scripts/workflow_doc.py --check

# Scaffold a new documentation page and wire into toctree
python3 <skill-dir>/scripts/workflow_doc.py --new-page macos 50-docker --title "Docker and Containers"

# Adding a whole new platform section (use the repository helper)
bin/new-section.sh 01-gentoo
```
