#!/usr/bin/env python3
"""
workflow_read.py - Read and inspect workstation toolchains from vibe-station docs.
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
    # Fallback to current working directory
    return Path.cwd()


def resolve_platform(platforms, query: str):
    q = query.lower()
    for p in platforms:
        if p.lower() == q:
            return p
    for p in platforms:
        if re.sub(r"^\d+-", "", p).lower() == q:
            return p
    for p in platforms:
        if q in p.lower():
            return p
    return None


def get_platforms(root: Path):
    source = root / "docs" / "source"
    platforms = {}
    if not source.exists():
        return platforms

    for item in sorted(source.iterdir()):
        if item.is_dir() and not item.name.startswith(("_", ".")):
            pages = sorted(item.glob("*.md"))
            if pages:
                platforms[item.name] = pages
    return platforms


def list_workflows(root: Path):
    platforms = get_platforms(root)
    print(f"vibe-station workflows ({root}):\n")
    for plat, pages in platforms.items():
        print(f"Platform / Layer: {plat}")
        for p in pages:
            # Read first header
            title = p.stem
            try:
                for line in p.read_text(encoding="utf-8").splitlines():
                    if line.startswith("# "):
                        title = line[2:].strip()
                        break
            except Exception:
                pass
            print(f"  • {p.name:<25} - {title}")
        print()


def search_workflows(root: Path, query: str):
    platforms = get_platforms(root)
    query_lower = query.lower()
    matches = []

    for plat, pages in platforms.items():
        for p in pages:
            try:
                text = p.read_text(encoding="utf-8")
                lines = text.splitlines()
                for i, line in enumerate(lines, 1):
                    if query_lower in line.lower():
                        matches.append((plat, p.name, i, line.strip()))
            except Exception:
                pass

    if not matches:
        print(f"No matches found for '{query}' in {root}")
        return

    print(f"Found {len(matches)} matches for '{query}':\n")
    for plat, page, line_num, content in matches[:30]:
        print(f"[{plat}/{page}:{line_num}] {content}")
    if len(matches) > 30:
        print(f"\n... and {len(matches) - 30} more matches.")


def show_platform_workflow(root: Path, platform_query: str, layer_query: str = None):
    platforms = get_platforms(root)
    matched_plat = resolve_platform(platforms, platform_query)

    if not matched_plat:
        print(f"Error: Unknown platform '{platform_query}'. Available: {', '.join(platforms.keys())}")
        sys.exit(1)

    pages = platforms[matched_plat]
    if layer_query:
        pages = [p for p in pages if layer_query.lower() in p.name.lower()]
        if not pages:
            print(f"No layer matching '{layer_query}' under {matched_plat}")
            sys.exit(1)

    for page in pages:
        print("=" * 80)
        print(f"Source: docs/source/{matched_plat}/{page.name}")
        print("=" * 80)
        print(page.read_text(encoding="utf-8"))
        print("\n")


def verify_live(root: Path, platform_query: str):
    platforms = get_platforms(root)
    matched_plat = resolve_platform(platforms, platform_query)

    if not matched_plat:
        print(f"Error: Unknown platform '{platform_query}'. Available: {', '.join(platforms.keys())}")
        sys.exit(1)

    pages = platforms[matched_plat]
    commands_to_run = []

    for page in pages:
        text = page.read_text(encoding="utf-8")
        # Extract commands from ```bash blocks under inspect / verify sections
        in_inspect_section = False
        in_code_block = False
        block_lines = []

        for line in text.splitlines():
            if line.startswith("## ") and any(k in line.lower() for k in ("inspect", "re-reading", "verify", "smoke")):
                in_inspect_section = True
            elif line.startswith("## ") and in_inspect_section:
                in_inspect_section = False

            if in_inspect_section:
                if line.strip().startswith("```bash") or line.strip().startswith("```sh"):
                    in_code_block = True
                    block_lines = []
                elif line.strip() == "```" and in_code_block:
                    in_code_block = False
                    cmd = "\n".join(block_lines).strip()
                    if cmd:
                        commands_to_run.append((page.name, cmd))
                elif in_code_block:
                    block_lines.append(line)

    if not commands_to_run:
        print(f"No inspection commands found in docs/source/{matched_plat}/")
        return

    print(f"Running live inspection commands for {matched_plat}...\n")
    for page_name, cmd in commands_to_run:
        print("-" * 60)
        print(f"From {page_name}:")
        print(f"$ {cmd}")
        print("-" * 60)
        try:
            res = subprocess.run(cmd, shell=True, text=True, capture_output=True, timeout=15)
            if res.stdout:
                print(res.stdout.strip())
            if res.stderr:
                print(f"[stderr] {res.stderr.strip()}")
            if res.returncode != 0:
                print(f"[Exit code: {res.returncode}]")
        except Exception as e:
            print(f"Execution failed: {e}")
        print()


def main():
    parser = argparse.ArgumentParser(description="Read and inspect vibe-station workstation workflows.")
    parser.add_argument("--root", type=Path, default=None, help="Path to vibe-station repo root")
    parser.add_argument("--list", action="store_true", help="List all documented platforms and layers")
    parser.add_argument("--search", type=str, help="Search workflows for a tool or pattern")
    parser.add_argument("--platform", type=str, help="Section or platform to read (e.g. macos, ubuntu, windows, tooling, development)")
    parser.add_argument("--layer", type=str, help="Specific layer/page within the platform")
    parser.add_argument("--verify", type=str, help="Run live verification/inspection commands for a platform")

    args = parser.parse_args()
    root = args.root or find_vibe_station_root()

    if args.list:
        list_workflows(root)
    elif args.search:
        search_workflows(root, args.search)
    elif args.verify:
        verify_live(root, args.verify)
    elif args.platform:
        show_platform_workflow(root, args.platform, args.layer)
    else:
        list_workflows(root)


if __name__ == "__main__":
    main()
