# workflow skills — reading and documenting station toolchains

vibe-station carries two agent skills to make workstation knowledge directly queryable and
authorable by AI agents across platforms:
- **`workflow-read`**: queries, searches, and verifies installed toolchains against documented baselines.
- **`workflow-doc`**: templates, scaffolds, and validates new documentation pages and toolchain layers.

Both skills conform to the canonical agent-skills format under `.agents/skills/` and are installed
to `~/.agents/skills/`, with symlinks into client-specific locations (`~/.claude/skills/`, `~/.qwen/skills/`).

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

To install the skills manually into `~/.agents/skills/` and symlink them into `~/.claude/skills/` and `~/.qwen/skills/`:

```bash
# Standard copy install
./install.sh

# Or with live symlinks for local development
./install.sh --link
```

## inspect skill layout

```bash
ls -ld ~/.agents/skills/workflow-read ~/.agents/skills/workflow-doc
test -f ~/.agents/skills/workflow-read/SKILL.md && echo "workflow-read: ok"
test -f ~/.agents/skills/workflow-doc/SKILL.md && echo "workflow-doc: ok"
```
