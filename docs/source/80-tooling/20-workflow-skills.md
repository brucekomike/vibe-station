# workflow skills — reading and documenting station toolchains

vibe-station carries two agent skills to make workstation knowledge directly queryable and
authorable by AI agents across platforms:
- **`workflow-read`**: queries, searches, and verifies installed toolchains against documented baselines.
- **`workflow-doc`**: templates, scaffolds, and validates new documentation pages and toolchain layers.

Both skills conform to the canonical agent-skills format under `.agents/skills/` and are installed
to `~/.agents/skills/` (read natively by Gemini CLI, OpenCode, and other Agent Skills clients),
with symlinks into client-specific locations (`~/.gemini/config/skills/` for Google Antigravity,
`~/.claude/skills/` for Claude Code, and `~/.qwen/skills/` for Qwen Code).

## at a glance

| skill | purpose | primary commands |
| --- | --- | --- |
| `workflow-read` | inspect documented toolchains, search for tools, and run live verification checks | `workflow_read.py --list`<br>`workflow_read.py --search <tool>`<br>`workflow_read.py --verify <platform>` |
| `workflow-doc` | scaffold layer documentation, wire `toctree`, and validate Sphinx documentation builds | `workflow_doc.py --check`<br>`workflow_doc.py --new-page <plat> <page>` |

## workflow-read

The reader skill provides structured access to all platform documentation:
- **List workflows**: displays all discovered platforms and layers.
- **Search**: performs case-insensitive search across all markdown documentation files.
- **Inspect**: dumps the exact documentation and setup notes for a specified layer.
- **Verify**: parses executable proof commands from `## inspect versions and paths` and `## re-reading the summary` blocks, runs them in the local shell, and presents live outputs.

```bash
# List all documented workflows
python3 .agents/skills/workflow-read/scripts/workflow_read.py --list

# Search for a specific tool (e.g. Qt, Python, Ninja)
python3 .agents/skills/workflow-read/scripts/workflow_read.py --search qt

# Show documented layer
python3 .agents/skills/workflow-read/scripts/workflow_read.py --platform macos --layer dev-tools

# Run live verification commands
python3 .agents/skills/workflow-read/scripts/workflow_read.py --verify macos
```

## workflow-doc

The documentation skill enforces vibe-station's editorial and architectural rules:
1. **Separation of code and documentation**: non-trivial scripts live in `src/<platform>/`, not raw markdown.
2. **Standard layer structure**: elevator pitch, tool summary table (`| tool | version | source | use |`), project setup steps, and verification commands.
3. **Table of contents wiring**: automatically wires scaffolded pages into the parent `index.md` `toctree`.
4. **Build confidence**: validates Sphinx markup and detects broken links or orphaned files.

```bash
# Validate documentation build
python3 .agents/skills/workflow-doc/scripts/workflow_doc.py --check

# Scaffold a new documentation page
python3 .agents/skills/workflow-doc/scripts/workflow_doc.py --new-page macos 50-docker --title "Docker and Containers"
```

## manual installation

To install the skills into `~/.agents/skills/` and link them into supported client directories:

| client | discovery path | how `install.sh` handles it |
| --- | --- | --- |
| Gemini CLI / OpenCode / Agent Skills clients | `~/.agents/skills/` | canonical copy or symlink (omits `~/.gemini/skills/` to avoid duplicate-skill conflict warnings in Gemini CLI) |
| Google Antigravity | `~/.gemini/config/skills/` | per-skill symlinks (skipped automatically if `~/.gemini/config/skills` already symlinks to `~/.agents/skills`) |
| Claude Code | `~/.claude/skills/` | per-skill symlinks |
| Qwen Code | `~/.qwen/skills/` | per-skill symlinks |

```bash
# Standard copy install
./install.sh

# Or with live symlinks for local development
./install.sh --link
```

In an interactive Gemini CLI session, reload newly installed skills with `/skills reload` and
verify with `/skills list`. In Google Antigravity, start a new conversation if the skills are not
listed yet.

## inspect skill layout

```bash
ls -ld ~/.agents/skills/workflow-read ~/.agents/skills/workflow-doc
test -f ~/.agents/skills/workflow-read/SKILL.md && echo "workflow-read: ok"
test -f ~/.agents/skills/workflow-doc/SKILL.md && echo "workflow-doc: ok"
test -f ~/.gemini/config/skills/workflow-read/SKILL.md && echo "antigravity workflow-read: ok"
test -f ~/.gemini/config/skills/workflow-doc/SKILL.md && echo "antigravity workflow-doc: ok"
```
