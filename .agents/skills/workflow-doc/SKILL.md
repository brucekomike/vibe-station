---
name: workflow-doc
description: Document, update, or structure toolchain workflows and environment recipes in vibe-station. Use when asked to document a new tool, record setup instructions, update Brewfile/packages baselines, or add a platform section to vibe-station.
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

Each platform documentation folder lives under `docs/source/`:
- `50-macos/`: Apple Silicon macOS + Homebrew
- `51-macos-legacy/`: Intel macOS + MacPorts
- `00-ubuntu/`: Ubuntu Linux
- `40-windows/`: Windows 11 + MSVC + Winget
- `90-common/`: Cross-platform workflows and knowledge (listed after all platform sections)

### 2. Separating Scripts from Prose

- **Never** write multi-step, fragile shell scripts directly in markdown prose.
- Store executable setup scripts, package lists, and baselines in `src/<platform>/`:
  - `src/macos/Brewfile` for Homebrew formulae.
  - `src/windows/packages.txt` for Winget packages.
  - `src/macos-legacy/*.sh` for MacPorts setup scripts.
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

- If creating a new page, add its filename stem to the `toctree` block in that platform's `index.md`.
- Update the platform summary table in `index.md`.

## Bundled Helpers

```bash
# Validate documentation build and toctree consistency
python3 <skill-dir>/scripts/workflow_doc.py --check

# Scaffold a new documentation page and wire into toctree
python3 <skill-dir>/scripts/workflow_doc.py --new-page macos 50-docker --title "Docker and Containers"

# Adding a whole new platform section (use the repository helper)
bin/new-section.sh 01-gentoo
```
