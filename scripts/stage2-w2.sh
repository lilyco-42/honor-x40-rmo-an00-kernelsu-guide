#!/usr/bin/env bash
# Stage 2: W2 root + detached chain_hook (loads kernelsu.ko/gidfix.ko, runs ksud stages).
# Must be a NEW process on the same boot after stage1-w1.sh.
set -euo pipefail
ADB=(adb)
[ -n "${ADB_SERIAL:-}" ] && ADB+=(-s "$ADB_SERIAL")
"${ADB[@]}" wait-for-device
"${ADB[@]}" shell 'rm -f /data/local/tmp/ksu_fne/chain_status /data/local/tmp/ksu_fne/chain.log'
"${ADB[@]}" shell 'cd /data/local/tmp/rmo217 && exec env \
 GL_MMAP_HOLD=1 GL_MMAP_HOLD_DELAY_US=4000 MCAST_SHIFT=22 GL_STAMP_SYNC=0 \
 GL_W2_ROUNDS=1 GL_W2_CRED_ADJ=0 GL_AIM_DM=1 GL_W1_ATTEMPTS=1 GL_ROUTE_ATTEMPTS=1 \
 GL_HOLD_CHAIN=1 GL_HOLD_WAITER=1 GL_PUNCH_IN_WINDOW=1 GL_PUNCH_DELAY_USEC=0 \
 GL_MCAST_ROUTE=1 GL_PROBE_BOOTID=0 GL_SPRAY_TEST=0 GL_MEMSTART_PROBE_SEC=8 \
 ./e8_mh'
"${ADB[@]}" shell 'echo "--- chain_status ---"; cat /data/local/tmp/ksu_fne/chain_status 2>/dev/null || true; echo; echo "--- modules ---"; grep -E "^(kernelsu|gidfix) " /proc/modules || true; echo "--- chain log tail ---"; tail -n 25 /data/local/tmp/ksu_fne/chain.log 2>/dev/null || true'
