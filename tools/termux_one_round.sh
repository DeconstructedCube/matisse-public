#!/data/data/com.termux/files/usr/bin/bash
# termux_one_round.sh — Termux entry wrapper for ksu_persist.sh
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
exec bash "$REPO/ksu_persist.sh" "$@"
