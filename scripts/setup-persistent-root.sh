#!/usr/bin/env bash
# Honor X40 RMO-AN00 persistent auto-root setup (Termux + Termux:Boot + local ADB TCP 5555).
# Run while KernelSU/root is already active on the device.
#
# Optional env:
#   ADB_SERIAL=xxx
#   TERMUX_APK=/path/termux-app.apk
#   TERMUX_BOOT_APK=/path/termux-boot.apk
#   TERMUX_WIDGET_APK=/path/termux-widget.apk
#   REROOT_APK=/path/RerootOneTap.apk
#   TERMUX_KEYS_DIR=./.termux-keys
set -euo pipefail
cd "$(dirname "$0")/.."
ADB=(adb)
[ -n "${ADB_SERIAL:-}" ] && ADB+=(-s "$ADB_SERIAL")
KEYS_DIR="${TERMUX_KEYS_DIR:-$PWD/.termux-keys}"

"${ADB[@]}" wait-for-device
"${ADB[@]}" shell 'su 0 id' >/dev/null 2>&1 || { echo "[-] root not active; run stage1-w1.sh + stage2-w2.sh first"; exit 1; }

install_apk() {
  local pkg="$1" apk="${2:-}"
  if "${ADB[@]}" shell pm list packages | tr -d '\r' | grep -q "package:$pkg"; then
    echo "[=] $pkg already installed"
  elif [ -n "$apk" ] && [ -f "$apk" ]; then
    echo "[+] installing $pkg from $apk"
    "${ADB[@]}" install -r "$apk" >/dev/null
  else
    echo "[!] $pkg not installed and no APK provided (set env path if needed)"
  fi
}
install_apk com.termux "${TERMUX_APK:-}"
install_apk com.termux.boot "${TERMUX_BOOT_APK:-}"
install_apk com.termux.widget "${TERMUX_WIDGET_APK:-}"
install_apk com.lyco.reroot "${REROOT_APK:-}"

# First launch extracts Termux bootstrap.
"${ADB[@]}" shell 'am start -n com.termux/.app.TermuxActivity >/dev/null 2>&1 || true; sleep 4'
for i in $(seq 1 20); do
  "${ADB[@]}" shell 'run-as com.termux test -d files/usr/bin' >/dev/null 2>&1 && break
  sleep 2
done

# Generate a fresh ADB keypair for Termux if absent.
mkdir -p "$KEYS_DIR"
chmod 700 "$KEYS_DIR"
if [ ! -f "$KEYS_DIR/adbkey" ] || [ ! -f "$KEYS_DIR/adbkey.pub" ]; then
  adb keygen "$KEYS_DIR/adbkey" >/dev/null
fi

"${ADB[@]}" shell 'rm -rf /data/local/tmp/honor_termux; mkdir -p /data/local/tmp/honor_termux'
for f in reroot.sh 01-reroot.sh Reroot.sh termux.properties; do
  "${ADB[@]}" push "termux/$f" "/data/local/tmp/honor_termux/$f" >/dev/null
done
"${ADB[@]}" push "$KEYS_DIR/adbkey" /data/local/tmp/honor_termux/adbkey >/dev/null
"${ADB[@]}" push "$KEYS_DIR/adbkey.pub" /data/local/tmp/honor_termux/adbkey.pub >/dev/null

"${ADB[@]}" shell 'su 0 sh -c "
set -e
H=/data/data/com.termux/files/home
U=\$(stat -c %u /data/data/com.termux)
mkdir -p \$H/.android \$H/.termux/boot \$H/.shortcuts
cp /data/local/tmp/honor_termux/reroot.sh \$H/reroot.sh
cp /data/local/tmp/honor_termux/01-reroot.sh \$H/.termux/boot/01-reroot.sh
cp /data/local/tmp/honor_termux/Reroot.sh \$H/.shortcuts/Reroot.sh
cp /data/local/tmp/honor_termux/termux.properties \$H/.termux/termux.properties
cp /data/local/tmp/honor_termux/adbkey \$H/.android/adbkey
cp /data/local/tmp/honor_termux/adbkey.pub \$H/.android/adbkey.pub
chown -R \$U:\$U \$H/.android \$H/.termux \$H/.shortcuts \$H/reroot.sh
chmod 700 \$H/.android
chmod 600 \$H/.android/adbkey \$H/.android/adbkey.pub
chmod 755 \$H/reroot.sh \$H/.termux/boot/01-reroot.sh \$H/.shortcuts/Reroot.sh
PUB=\$(cat /data/local/tmp/honor_termux/adbkey.pub)
grep -qF \"\$PUB\" /data/misc/adb/adb_keys 2>/dev/null || echo \"\$PUB\" >> /data/misc/adb/adb_keys
chown system:shell /data/misc/adb/adb_keys
chmod 640 /data/misc/adb/adb_keys
"'

# Termux local ADB tool (android-tools 37 needs libc++ >= 30; bootstrap ships 27c).
"${ADB[@]}" shell 'run-as com.termux sh -c "export PREFIX=/data/data/com.termux/files/usr HOME=/data/data/com.termux/files/home PATH=/data/data/com.termux/files/usr/bin:\$PATH LD_LIBRARY_PATH=/data/data/com.termux/files/usr/lib TMPDIR=/data/data/com.termux/files/usr/tmp; mkdir -p \$TMPDIR; if ! \$PREFIX/bin/adb version >/dev/null 2>&1; then echo deb https://mirror.iscas.ac.cn/termux/apt/termux-main stable main > \$PREFIX/etc/apt/sources.list; apt update -y; apt install -y android-tools libc++; fi; \$PREFIX/bin/adb version | head -2"'

# Persistent auto-ADB:
# - allow_charging_adb=1 stops Honor UsbDeviceManager from stripping adb at boot completed
# - persist.sys.usb.config=mass_storage,adb keeps sys.usb.set_default=false (no "mtp")
# - do NOT change sys.usb.config from userspace scripts while adbd is running
"${ADB[@]}" shell 'su 0 sh -c "settings put global allow_charging_adb 1; settings put global adb_enabled 1; setprop persist.sys.usb.config mass_storage,adb; setprop persist.sys.usb.rework true; setprop persist.adb.tcp.port 5555; setprop service.adb.tcp.port 5555"'

# Battery / background allowances (Honor startup manager still needs UI manual allow).
"${ADB[@]}" shell 'su 0 sh -c "for p in com.termux com.termux.boot com.termux.widget com.lyco.reroot; do dumpsys deviceidle whitelist +\$p >/dev/null 2>&1; cmd appops set \$p RUN_ANY_IN_BACKGROUND allow 2>/dev/null || true; done"'
"${ADB[@]}" shell 'am start -n com.termux.boot/.BootActivity >/dev/null 2>&1 || true; sleep 1; am start -n com.lyco.reroot/.MainActivity >/dev/null 2>&1 || true; sleep 1; monkey -p com.termux.widget -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 || true'

cat <<'MSG'
[+] Termux / Termux:Boot / local ADB / scripts deployed.

IMPORTANT (Honor MagicOS):
  设置 > 应用 > 应用启动管理
  将 Termux、Termux:Boot、Termux:Widget 改为「手动管理」，
  并打开：允许自启动、允许关联启动、允许后台活动。

Then reboot. After boot, ADB stays up automatically (mass_storage,adb),
Termux:Boot runs ~/.termux/boot/01-reroot.sh -> ~/reroot.sh -> local adb
127.0.0.1:5555 -> stage1 + stage2 + KernelSU. No host/computer is needed.
Check on device:
  run-as com.termux cat files/home/reroot-boot.log   # from an adb shell
  su 0 id
  grep kernelsu /proc/modules
MSG
