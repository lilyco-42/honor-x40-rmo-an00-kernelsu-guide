#!/usr/bin/env bash
# Verify KernelSU root and installed apps.
set -euo pipefail
ADB=(adb)
[ -n "${ADB_SERIAL:-}" ] && ADB+=(-s "$ADB_SERIAL")
"${ADB[@]}" shell 'su 0 sh -c "id; getenforce; cat /sys/module/module/parameters/sig_enforce 2>/dev/null; grep -E \"^(kernelsu|gidfix|setmgr) \" /proc/modules; /data/adb/ksud --version; /data/adb/ksud debug info | head -n 8"'
"${ADB[@]}" shell 'pm list packages | grep -E "kernelsu|li.songe.gkd|telemetrycleaner|shizuku|coderstory|aistra|tsng" | sort'
"${ADB[@]}" shell 'dumpsys accessibility | grep -E "label=GKD|Enabled services" | head -n 4'
