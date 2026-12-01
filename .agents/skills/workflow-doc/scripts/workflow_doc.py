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
    candidates = [
        Path.cwd(),
        Path(__file__).resolve().parent.parent.parent.parent,
        Path.home() / "Workspace" / "vibe-station",
    ]
    for c in candidates:
        if (c / "docs" / "source" / "conf.py").is_file():
            return c
    return Path.cwd()


def check_docs(root: Path):
    print(f"Checking documentation build in {root}...\n")
    # Check for venv python or system python
    venv_python = root / ".venv" / "bin" / "python3"
    workspace_venv = Path.home() / "Workspace" / ".venv" / "bin" / "activate"

    cmd = "make -C docs html"
    if workspace_venv.exists():
        cmd = f"source {workspace_venv} && make -C docs html"

    res = subprocess.run(cmd, shell=True, cwd=root, text=True, capture_output=True)
    if res.returncode == 0:
        print("✅ Sphinx documentation build succeeded cleanly!")
        print(res.stdout.strip().splitlines()[-1] if res.stdout else "")
    else:
        print("❌ Sphinx documentation build failed:")
        if res.stdout:
            print(res.stdout)
        if res.stderr:
            print(res.stderr)
        sys.exit(1)


def scaffold_page(root: Path, platform: str, page_name: str, title: str):
    source = root / "docs" / "source"
    target_dir = None
    for p in source.iterdir():
        if p.is_dir() and platform.lower() in p.name.lower():
            target_dir = p
            break

    if not target_dir:
        print(f"Error: Could not locate platform directory matching '{platform}' in {source}")
        sys.exit(1)

    if not page_name.endswith(".md"):
        page_name += ".md"

    file_path = target_dir / page_name
    if file_path.exists():
        print(f"Error: File already exists: {file_path}")
        sys.exit(1)

    content = f"""# {title}

Summary of {title.lower()} configuration and toolchain layers.

| tool | version | source | use |
| --- | --- | --- | --- |
| example-tool | 1.0.0 | Homebrew / system | description of role |

## Setup and configuration

Describe the reproducible setup steps here. For non-trivial scripts, store the implementation
under `src/{target_dir.name}/` and reference it with a literal block.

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
