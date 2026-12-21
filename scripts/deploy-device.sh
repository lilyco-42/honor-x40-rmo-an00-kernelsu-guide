#!/usr/bin/env bash
# Push Honor X40 RMO-AN00 GhostLock + KernelSU deploy payload to device.
# Usage: ADB_SERIAL=xxxx ./scripts/deploy-device.sh
set -euo pipefail
cd "$(dirname "$0")/.."
ADB=(adb)
[ -n "${ADB_SERIAL:-}" ] && ADB+=(-s "$ADB_SERIAL")

"${ADB[@]}" wait-for-device
"${ADB[@]}" shell 'mkdir -p /data/local/tmp/ksu_fne /data/local/tmp/rmo217; rm -f /data/local/tmp/ksu_fne/chain_status /data/local/tmp/ksu_fne/chain.log'
for f in chain_hook.sh kernelsu.ko gidfix.ko setmgr.ko ksu_rules klnprobe.ko probe.ko load_ko kmsg_dumper ksud magiskpolicy; do
  "${ADB[@]}" push "deploy/$f" "/data/local/tmp/ksu_fne/$f" >/dev/null
done
"${ADB[@]}" push deploy/fne_syms.txt.gz /data/local/tmp/ksu_fne/fne_syms.txt.gz >/dev/null
"${ADB[@]}" shell 'gunzip -c /data/local/tmp/ksu_fne/fne_syms.txt.gz > /data/local/tmp/ksu_fne/fne_syms.txt 2>/dev/null || (command -v gzip >/dev/null && gzip -dc /data/local/tmp/ksu_fne/fne_syms.txt.gz > /data/local/tmp/ksu_fne/fne_syms.txt)'
"${ADB[@]}" push deploy/ghostlock_rmo217 /data/local/tmp/rmo217/e8_mh >/dev/null
"${ADB[@]}" push deploy/ghostlock_rmo217_chain /data/local/tmp/rmo217/e8_mh_chain >/dev/null
"${ADB[@]}" shell 'chmod 755 /data/local/tmp/ksu_fne/chain_hook.sh /data/local/tmp/ksu_fne/ksud /data/local/tmp/ksu_fne/magiskpolicy /data/local/tmp/ksu_fne/load_ko /data/local/tmp/ksu_fne/kmsg_dumper /data/local/tmp/rmo217/e8_mh /data/local/tmp/rmo217/e8_mh_chain; sync; ls -lh /data/local/tmp/ksu_fne/ | tail -n 8'
echo "[+] deploy complete"
