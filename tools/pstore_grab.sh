#!/data/data/com.termux/files/usr/bin/bash
# pstore_grab.sh — Read /sys/fs/pstore crash logs on device via Shizuku (rish).
# Note: /sys/fs/pstore lacks directory read permission (o+r), so listing fails,
# but direct file reads on console-ramoops-0 succeed under shell (uid 2000).
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
TAG="${1:-$(date +%Y%m%d_%H%M%S)}"
OUT="$REPO/logs_raw/pstore"
mkdir -p "$OUT"

log() { printf '[pstore %s] %s\n' "$(date +%H:%M:%S)" "$*"; }

RISH=""
for c in "$HOME/rish" "$HOME/rish/rish" "/sdcard/Download/rish"; do
  [ -f "$c" ] && RISH="$c" && break
done
if [ -z "$RISH" ]; then
  log "Error: rish not found in ~/rish"
  exit 1
fi

RISH_DIR="$(dirname "$RISH")"
rsh() { (cd "$RISH_DIR" && timeout 25 bash ./rish -c "$1" </dev/null) 2>/dev/null; }

GOT=0
for name in console-ramoops-0 pmsg-ramoops-0 dmesg-ramoops-0 console-ramoops; do
  dest="$OUT/${TAG}_${name}.txt"
  if rsh "cat /sys/fs/pstore/$name 2>/dev/null" > "$dest" && [ -s "$dest" ]; then
    sz=$(wc -c < "$dest" | tr -d ' ')
    if [ "$sz" -gt 64 ]; then
      log "Saved $name (${sz} bytes) -> $dest"
      GOT=$((GOT + 1))
    else
      rm -f "$dest"
    fi
  else
    rm -f "$dest"
  fi
done

if [ "$GOT" -eq 0 ]; then
  log "No pstore logs found (buffer empty or not readable)."
  exit 1
fi

MAIN_LOG="$OUT/${TAG}_console-ramoops-0.txt"
if [ -s "$MAIN_LOG" ]; then
  log "--- Crash Summary ($(basename "$MAIN_LOG")) ---"
  grep -n -E 'Kernel panic|Unable to handle|Internal error|BUG:|pc :|Call trace|Kernel Offset' "$MAIN_LOG" | head -n 15 || true
fi
