#!/usr/bin/env bash
# Stage 1: GhostLock W1 + W1b (SELinux permissive + sig_enforce=N)
# Run on a fresh boot before stage2-w2.sh.
set -euo pipefail
ADB=(adb)
[ -n "${ADB_SERIAL:-}" ] && ADB+=(-s "$ADB_SERIAL")
"${ADB[@]}" wait-for-device
"${ADB[@]}" shell 'rm -f /data/local/tmp/ksu_fne/chain_status /data/local/tmp/ksu_fne/chain.log'
"${ADB[@]}" shell 'cd /data/local/tmp/rmo217 && exec env \
 GL_AIM_DM=1 GL_W1_ATTEMPTS=1 GL_ROUTE_ATTEMPTS=1 \
 GL_HOLD_CHAIN=1 GL_HOLD_WAITER=1 GL_PUNCH_IN_WINDOW=1 GL_PUNCH_DELAY_USEC=0 \
 GL_MCAST_ROUTE=1 GL_PROBE_BOOTID=0 GL_SPRAY_TEST=0 GL_STAMP_SYNC=0 \
 GL_MEMSTART_PROBE_SEC=8 GL_STAMP_ECHO=1 \
 GL_MMAP_HOLD=1 GL_MMAP_HOLD_DELAY_US=4000 MCAST_SHIFT=22 \
 ./e8_mh --write1'
"${ADB[@]}" shell 'echo "enforce=$(getenforce)"; echo "sig_enforce=$(cat /sys/module/module/parameters/sig_enforce 2>/dev/null)"'
