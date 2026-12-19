#!/usr/bin/env bash
# install-skills.sh — install vibe-station agent skills (workflow-read, workflow-doc)
#
# Installs canonically to ~/.agents/skills (read natively by Gemini CLI, OpenCode,
# and other Agent Skills clients) and links into ~/.gemini/config/skills (Google
# Antigravity), ~/.claude/skills, and ~/.qwen/skills.
# Supports --link for active development (symlinking from the repository).
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
SRC="${SCRIPT_DIR}/.agents/skills"
DST="${HOME}/.agents/skills"
# Gemini CLI discovers ~/.agents/skills natively alongside ~/.gemini/skills;
# omitting ~/.gemini/skills avoids duplicate-skill conflict warnings in Gemini CLI.
# Google Antigravity discovers global skills in ~/.gemini/config/skills.
LINK_ROOTS=(
  "${HOME}/.gemini/config/skills"
  "${HOME}/.claude/skills"
  "${HOME}/.qwen/skills"
)
USE_SYMLINK=false
CREATE_LINKS=true

while [[ $# -gt 0 ]]; do
  case "$1" in
    --link)
      USE_SYMLINK=true
      shift
      ;;
    --dst)
      [[ $# -ge 2 ]] || { echo "Error: --dst requires a directory path" >&2; exit 1; }
      DST="$2"
      shift 2
      ;;
    --no-links)
      CREATE_LINKS=false
      shift
      ;;
    -h|--help)
      cat <<EOF
Usage: $(basename "$0") [options]

Installs vibe-station skills (workflow-read, workflow-doc) for Agent Skills-compatible clients,
including Google Antigravity, Gemini CLI, Claude Code, Qwen Code, and OpenCode.

Options:
  --link        Symlink directly to repository skill folders instead of copying (best for development)
  --dst <path>  Target canonical skills directory (default: ~/.agents/skills)
  --no-links    Install only to the canonical destination without creating client symlinks
  -h, --help    Show this help message

Default install targets:
  Canonical:  ~/.agents/skills/<skill-name>         (Gemini CLI, OpenCode, Agent Skills standard)
  Symlinks:   ~/.gemini/config/skills/<skill-name>  (Google Antigravity; skipped if aliased to canonical)
              ~/.claude/skills/<skill-name>         (Claude Code)
              ~/.qwen/skills/<skill-name>           (Qwen Code)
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
DST_REAL="$(cd -P "$DST" && pwd)"

ACTIVE_LINK_ROOTS=()
ALIASED_LINK_ROOTS=()
if [ "$CREATE_LINKS" = true ]; then
  for root in "${LINK_ROOTS[@]}"; do
    if [[ -L "$root" && ! -e "$root" ]]; then
      echo "Warning: skipping broken symlink target: ${root}" >&2
      continue
    fi
    mkdir -p "$root"
    root_real="$(cd -P "$root" && pwd)"
    if [[ "$root_real" == "$DST_REAL" ]]; then
      # Already resolves to the canonical destination (e.g., ~/.gemini/config/skills -> ~/.agents/skills).
      # Skip per-skill symlinks to avoid clobbering canonical entries with self-referential links.
      ALIASED_LINK_ROOTS+=("$root")
    else
      ACTIVE_LINK_ROOTS+=("$root")
    fi
  done
fi

echo "Installing vibe-station skills..."
echo "Destination: ${DST}"
echo

for skill in "$SRC"/*/; do
  [[ -d "$skill" ]] || continue
  skill="${skill%/}"
  name="$(basename "$skill")"

  rm -rf "${DST:?}/$name"

  if [ "$USE_SYMLINK" = true ]; then
    ln -s "$skill" "$DST/$name"
    install_mode="symlink"
  else
    mkdir -p "$DST/$name"
    cp -R "$skill/." "$DST/$name/"
    install_mode="copied"
  fi

  chmod 755 "$DST/$name/scripts/"*.py 2>/dev/null || true
  chmod 755 "$DST/$name/scripts/"*.sh 2>/dev/null || true

  if [[ ${#ACTIVE_LINK_ROOTS[@]} -gt 0 ]]; then
    for root in "${ACTIVE_LINK_ROOTS[@]}"; do
      rm -rf "${root:?}/$name"
      ln -s "${DST_REAL}/${name}" "${root}/${name}"
    done
  fi

  status="$([[ -f "$DST/$name/SKILL.md" ]] && echo "OK ($install_mode)" || echo "MISSING")"
  printf '  %-20s %s\n' "$name" "$status"
done

echo
echo "Skills installed successfully."
if [[ ${#ACTIVE_LINK_ROOTS[@]} -gt 0 ]]; then
  echo "Linked into:"
  for root in "${ACTIVE_LINK_ROOTS[@]}"; do
    echo "  • ${root}"
  done
fi
if [[ ${#ALIASED_LINK_ROOTS[@]} -gt 0 ]]; then
  echo "Already aliased to destination (no per-skill symlink needed):"
  for root in "${ALIASED_LINK_ROOTS[@]}"; do
    echo "  • ${root} -> ${DST_REAL}"
  done
fi
echo
echo "Gemini CLI: reads ${DST} natively — reload in an interactive session with: /skills reload"
echo "Antigravity: discovers skills via ~/.gemini/config/skills (open a new conversation if not listed)"
echo "Claude Code / Qwen Code: verify via skill listing in the respective client"
