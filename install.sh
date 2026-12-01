#!/usr/bin/env bash
# install.sh — convenience wrapper to install vibe-station agent skills
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
exec bash "${SCRIPT_DIR}/bin/install-skills.sh" "$@"
