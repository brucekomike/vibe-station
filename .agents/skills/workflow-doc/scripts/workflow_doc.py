#!/usr/bin/env python3
"""
workflow_doc.py - Tooling to scaffold, validate, and document workflows in vibe-station.
"""

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path


def find_vibe_station_root() -> Path:
    candidates = []
    env_root = os.environ.get("VIBE_STATION_ROOT")
    if env_root:
        candidates.append(Path(env_root).expanduser())
    cwd = Path.cwd().resolve()
    candidates.append(cwd)
    candidates.extend(cwd.parents)
    candidates.extend([
        Path(__file__).resolve().parent.parent.parent.parent,
        Path.home() / "Workspace" / "vibe-station",
    ])
    for c in candidates:
        if (c / "docs" / "source" / "conf.py").is_file():
            return c
    return Path.cwd()


def find_sphinx_build(root: Path):
    venv_candidates = []
    active_venv = os.environ.get("VIRTUAL_ENV")
    if active_venv:
        venv_candidates.append(Path(active_venv))
    venv_candidates.extend([
        root / ".venv",
        Path.home() / "Workspace" / ".venv",
        Path.home() / ".venv",
    ])
    for venv in venv_candidates:
        for rel in ("bin/sphinx-build", "Scripts/sphinx-build.exe"):
            candidate = venv / rel
            if candidate.is_file():
                return candidate
    return None


def resolve_section_dir(source: Path, query: str):
    dirs = [p for p in sorted(source.iterdir()) if p.is_dir() and not p.name.startswith(("_", "."))]
    q = query.lower()
    for p in dirs:
        if p.name.lower() == q:
            return p
    for p in dirs:
        if re.sub(r"^\d+-", "", p.name).lower() == q:
            return p
    for p in dirs:
        if q in p.name.lower():
            return p
    return None


def check_docs(root: Path):
    print(f"Checking documentation build in {root}...\n")
    env = os.environ.copy()
    cmd = ["make", "-C", "docs", "html"]
    sphinx_build = find_sphinx_build(root)
    if sphinx_build:
        env["PATH"] = f"{sphinx_build.parent}{os.pathsep}{env.get('PATH', '')}"
        cmd.append(f"SPHINXBUILD={sphinx_build}")

    res = subprocess.run(cmd, cwd=root, env=env, text=True, capture_output=True)
    if res.returncode == 0:
        print("✅ Sphinx documentation build succeeded cleanly!")
        lines = res.stdout.strip().splitlines()
        if lines:
            print(lines[-1])
    else:
        print("❌ Sphinx documentation build failed:")
        if res.stdout:
            print(res.stdout)
        if res.stderr:
            print(res.stderr)
        sys.exit(1)


def scaffold_page(root: Path, platform: str, page_name: str, title: str):
    source = root / "docs" / "source"
    target_dir = resolve_section_dir(source, platform)

    if not target_dir:
        available = [p.name for p in sorted(source.iterdir()) if p.is_dir() and not p.name.startswith(("_", "."))]
        print(f"Error: Could not locate section directory matching '{platform}' in {source}. Available: {', '.join(available)}")
        sys.exit(1)

    if not page_name.endswith(".md"):
        page_name += ".md"

    file_path = target_dir / page_name
    if file_path.exists():
        print(f"Error: File already exists: {file_path}")
        sys.exit(1)

    src_slug = re.sub(r"^\d+-", "", target_dir.name)
    content = f"""# {title}

Summary of {title.lower()} configuration and toolchain layers.

| tool | version | source | use |
| --- | --- | --- | --- |
| example-tool | 1.0.0 | Homebrew / system | description of role |

## Setup and configuration

Describe the reproducible setup steps here. For non-trivial scripts, store the implementation
under `src/{src_slug}/` and reference it with a literal block.

## inspect versions and paths

```bash
command -v example-tool
example-tool --version
```
"""
    file_path.write_text(content, encoding="utf-8")
    print(f"✅ Created page at: {file_path}")

    # Wire into index.md toctree
    index_md = target_dir / "index.md"
    if index_md.exists():
        index_text = index_md.read_text(encoding="utf-8")
        stem = Path(page_name).stem
        if stem not in index_text:
            # Insert before the end of the toctree block
            toctree_re = re.compile(r"(```{toctree}[^`]*```)", re.DOTALL)
            m = toctree_re.search(index_text)
            if m:
                block = m.group(1)
                lines = block.splitlines()
                # Insert before the closing ```
                lines.insert(-1, stem)
                new_block = "\n".join(lines)
                index_text = index_text[:m.start()] + new_block + index_text[m.end():]
                index_md.write_text(index_text, encoding="utf-8")
                print(f"✅ Wired '{stem}' into {index_md} toctree.")


def main():
    parser = argparse.ArgumentParser(description="Document and validate vibe-station workflows.")
    parser.add_argument("--root", type=Path, default=None, help="Path to vibe-station repo root")
    parser.add_argument("--check", action="store_true", help="Validate docs build and check consistency")
    parser.add_argument("--new-page", nargs=2, metavar=("PLATFORM", "PAGENAME"), help="Scaffold a new markdown page")
    parser.add_argument("--title", type=str, default="New Layer", help="Title for the scaffolded page")

    args = parser.parse_args()
    root = args.root or find_vibe_station_root()

    if args.check:
        check_docs(root)
    elif args.new_page:
        scaffold_page(root, args.new_page[0], args.new_page[1], args.title)
    else:
        check_docs(root)


if __name__ == "__main__":
    main()
