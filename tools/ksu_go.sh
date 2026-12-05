#!/system/bin/sh
# ksu_go.sh — Executed as uid=0 by preload.so when the credential overwrite lands.
# Patches SELinux policy if needed and invokes ksud late-load (or insmod fallback).
set -u

TMPD="${MATISSE_TMPD:-/data/local/tmp}"
KMI="${KSU_KMI:-android12-5.10}"
KO_DEV="${TMPD}/kernelsu_gki209.ko"

echo "=== ksu_go start $(date) uid=$(id -u) ==="
echo "uname=$(uname -r)"
echo "getenforce=$(getenforce 2>/dev/null || echo unknown)"
echo "KMI=$KMI"

if [ "$(id -u)" != "0" ]; then
  echo "[!] ksu_go invoked with non-root uid=$(id -u), aborting"
  exit 1
fi

chmod 644 "${TMPD}/ksu_go.log" 2>/dev/null || true

if [ "$(grep -cE '^(ksu|kernelsu)' /proc/modules 2>/dev/null || echo 0)" -ge 1 ]; then
  echo "[*] KernelSU module already active in /proc/modules"
  echo "loaded $(date)" > "${TMPD}/ksu_done.txt"
  chmod 644 "${TMPD}/ksu_done.txt" 2>/dev/null || true
  exit 0
fi

LOCK="${TMPD}/.ksu_go.lock"
if [ -f "$LOCK" ]; then
  echo "[*] Concurrent ksu_go run in progress, exiting"
  exit 0
fi
touch "$LOCK" 2>/dev/null || true
trap 'rm -f "$LOCK" 2>/dev/null; chmod 644 "${TMPD}/ksu_go.log" 2>/dev/null || true' EXIT

# 1. Best-effort SELinux binary policy header fixup (byte offset 23 |= 0xC0)
if [ -r /sys/fs/selinux/policy ] && command -v load_policy >/dev/null 2>&1; then
  echo "[*] policy fixup (best effort)"
  POL="${TMPD}/selinux_policy.patched"
  if cp -f /sys/fs/selinux/policy "$POL" 2>/dev/null; then
    printf '\xc0' | dd of="$POL" bs=1 seek=23 count=1 conv=notrunc 2>/dev/null || true
    load_policy "$POL" 2>/dev/null
    echo "[*] load_policy rc=$?"
    rm -f "$POL"
  fi
fi

# 2. Locate ksud binary and run late-load
KSUD=""
for cand in "${TMPD}/ksud" /data/adb/ksud /data/adb/ksu/bin/ksud /system/bin/ksud \
            /data/data/me.weishu.kernelsu/lib/libksud.so \
            /data/data/com.rifsxd.ksunext/lib/libksud.so \
            /data/data/com.sukisu.ultra/lib/libksud.so; do
  if [ -x "$cand" ]; then
    KSUD="$cand"
    break
  fi
done
if [ -z "$KSUD" ]; then
  for pkg in me.weishu.kernelsu com.rifsxd.ksunext com.sukisu.ultra; do
    APK_PATH=$(pm path "$pkg" 2>/dev/null | head -1 | sed 's/^package://' || true)
    [ -n "$APK_PATH" ] || continue
    for cand_lib in "$(dirname "$APK_PATH")/lib/arm64/libksud.so" \
                    "$(dirname "$APK_PATH")/lib/arm64-v8a/libksud.so" \
                    /data/app/*"$pkg"*/lib/arm64*/libksud.so; do
      if [ -x "$cand_lib" ]; then
        KSUD="$cand_lib"
        break 2
      fi
    done
    if [ -z "$KSUD" ] && command -v unzip >/dev/null 2>&1 && [ -f "$APK_PATH" ]; then
      for entry in "lib/arm64-v8a/libksud.so" "lib/arm64/libksud.so"; do
        if unzip -p "$APK_PATH" "$entry" > "${TMPD}/ksud" 2>/dev/null && [ -s "${TMPD}/ksud" ]; then
          chmod 755 "${TMPD}/ksud" 2>/dev/null || true
          KSUD="${TMPD}/ksud"
          break 2
        fi
      done
    fi
  done
fi
if [ -n "$KSUD" ]; then
  echo "[*] ksud late-load kmi=$KMI bin=$KSUD"
  "$KSUD" late-load --kmi "$KMI" --allow-shell
  echo "[*] late-load rc=$?"
elif [ -r "$KO_DEV" ]; then
  echo "[*] ksud not found; falling back to insmod $KO_DEV"
  insmod "$KO_DEV" 2>&1
  echo "[*] insmod rc=$?"
else
  echo "[!] neither ksud nor $KO_DEV found"
fi

MOD_COUNT=$(grep -cE '^(ksu|kernelsu)' /proc/modules 2>/dev/null || echo 0)
echo "[*] modules: $MOD_COUNT"
grep -E '^(ksu|kernelsu)' /proc/modules 2>/dev/null || true

if [ "$MOD_COUNT" -ge 1 ]; then
  echo "loaded $(date)" > "${TMPD}/ksu_done.txt"
  chmod 644 "${TMPD}/ksu_done.txt" 2>/dev/null || true
fi

echo "=== ksu_go done ==="
