#!/data/data/com.termux/files/usr/bin/bash
# setup_termux.sh — One-shot Termux environment bootstrap for matisse-public.
# Installs minimal build dependencies (clang, make), stages Shizuku rish files
# with Android 14+ compatible permissions, and builds preload.so.
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"

log() {
  printf '[setup %s] %s\n' "$(date +%H:%M:%S)" "$*"
}

die() {
  printf '[setup ERROR] %s\n' "$*" >&2
  exit 1
}

# 1. Install minimal build toolchain if missing
MISSING_PKGS=()
command -v clang >/dev/null 2>&1 || MISSING_PKGS+=(clang)
command -v make >/dev/null 2>&1 || MISSING_PKGS+=(make)

if [ "${#MISSING_PKGS[@]}" -gt 0 ]; then
  command -v pkg >/dev/null 2>&1 || die "Missing ${MISSING_PKGS[*]} and 'pkg' command is unavailable."
  log "Installing missing Termux package(s): ${MISSING_PKGS[*]}"
  pkg update -y
  pkg install -y "${MISSING_PKGS[@]}"
else
  log "Build tools already installed (clang + make)."
fi

command -v clang >/dev/null 2>&1 || die "clang installation failed."
command -v make >/dev/null 2>&1 || die "make installation failed."

# 2. Stage rish + rish_shizuku.dex into ~/ with Android 14+ compatible permissions
stage_rish_from() {
  local src_dir="$1"
  [ -f "$src_dir/rish" ] || return 1
  if [ "$src_dir" != "$HOME" ]; then
    cp -f "$src_dir/rish" "$HOME/rish"
    if [ -f "$src_dir/rish_shizuku.dex" ]; then
      chmod 600 "$HOME/rish_shizuku.dex" 2>/dev/null || true
      cp -f "$src_dir/rish_shizuku.dex" "$HOME/rish_shizuku.dex"
    fi
    log "Copied rish files from $src_dir to $HOME"
  fi
  chmod 700 "$HOME/rish"
  if [ -f "$HOME/rish_shizuku.dex" ]; then
    chmod 400 "$HOME/rish_shizuku.dex"
  fi
  return 0
}

RISH_READY=0
for dir in "$HOME" "$HOME/rish" "/sdcard/Download" "/storage/emulated/0/Download"; do
  if [ -f "$dir/rish" ] && [ -f "$dir/rish_shizuku.dex" ]; then
    if [ "$dir" = "$HOME" ] || [ "$dir" = "$HOME/rish" ]; then
      chmod 700 "$dir/rish" 2>/dev/null || true
      chmod 400 "$dir/rish_shizuku.dex" 2>/dev/null || true
      log "Shizuku rish ready in $dir"
    else
      stage_rish_from "$dir"
    fi
    RISH_READY=1
    break
  fi
done

if [ "$RISH_READY" = "0" ]; then
  log "WARN: rish / rish_shizuku.dex not found in ~/ or Download/."
  log "      Open Shizuku -> 'Use Shizuku in terminal apps' -> export files to ~/ (or Download/) and re-run."
fi

# 3. Build preload.so
log "Building preload.so in payload_src/mt87_build..."
make -C "$REPO/payload_src/mt87_build"

# 4. Run read-only preflight if rish is staged
if [ "$RISH_READY" = "1" ]; then
  log "Running read-only preflight check..."
  if ! bash "$REPO/ksu_persist.sh" --preflight; then
    log "Preflight exited non-zero (start Shizuku service and run: bash ksu_persist.sh --preflight)."
  fi
else
  log "Build complete. Export rish + rish_shizuku.dex from Shizuku, then run: bash ksu_persist.sh --preflight"
fi
