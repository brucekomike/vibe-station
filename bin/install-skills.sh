#!/usr/bin/env bash
# install-skills.sh — install vibe-station agent skills (workflow-read, workflow-doc)
#
# Installs to ~/.agents/skills and links into ~/.claude/skills and ~/.qwen/skills.
# Supports --link for active development (symlinking from the repository).
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
SRC="${SCRIPT_DIR}/.agents/skills"
DST="${HOME}/.agents/skills"
LINK_ROOTS=("${HOME}/.claude/skills" "${HOME}/.qwen/skills")
USE_SYMLINK=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --link)
      USE_SYMLINK=true
      shift
      ;;
    --dst)
      DST="$2"
      shift 2
      ;;
    -h|--help)
      cat <<EOF
Usage: $(basename "$0") [options]

Installs vibe-station skills (workflow-read, workflow-doc) for Agent Skills-compatible clients.

Options:
  --link        Symlink directly to repository skill folders instead of copying (best for development)
  --dst <path>  Target skills directory (default: ~/.agents/skills)
  -h, --help    Show this help message

Default install targets:
  Canonical:  ~/.agents/skills/<skill-name>
  Symlinks:   ~/.claude/skills/<skill-name>
              ~/.qwen/skills/<skill-name>
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

[[ -d "$SRC" ]] || { echo "Error: No skills directory found at ${SRC}" >&2; exit 1; }

mkdir -p "$DST"

echo "Installing vibe-station skills..."
echo "Destination: ${DST}"
echo

for skill in "$SRC"/*/; do
  [[ -d "$skill" ]] || continue
  name="$(basename "$skill")"

  rm -rf "${DST:?}/$name"

  if [ "$USE_SYMLINK" = true ]; then
    ln -s "$skill" "$DST/$name"
    install_mode="symlink"
  else
    cp -R "$skill" "$DST/$name"
    install_mode="copied"
  fi

  chmod 755 "$DST/$name/scripts/"*.py 2>/dev/null || true
  chmod 755 "$DST/$name/scripts/"*.sh 2>/dev/null || true

  for root in "${LINK_ROOTS[@]}"; do
    mkdir -p "$root"
    rm -rf "${root:?}/$name"
    ln -s "$DST/$name" "$root/$name"
  done

  status="$([[ -f "$DST/$name/SKILL.md" ]] && echo "OK ($install_mode)" || echo "MISSING")"
  printf '  %-20s %s\n' "$name" "$status"
done

echo
echo "Skills installed successfully."
echo "Linked into:"
for root in "${LINK_ROOTS[@]}"; do
  echo "  • ${root}"
done
echo
echo "To reload skills in an interactive Gemini CLI session: /skills reload"
echo "To verify in Qwen / Claude Code: run skill listing in the respective client"
