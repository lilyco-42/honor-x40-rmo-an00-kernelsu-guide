#!/system/bin/sh
# RMO-AN00 KernelSU late-load + userspace bring-up chain (GhostLock root child)
D=/data/local/tmp/ksu_fne
L=$D/chain.log
ST=$D/chain_status
exec >>$L 2>&1
export PATH=/system/bin:/system/xbin:/vendor/bin:$PATH
echo "=== rmo chain start $(date) pid=$$ ==="
id 2>&1; getenforce 2>&1; uname -r 2>&1
chmod 755 $D/load_ko $D/kmsg_dumper $D/chain_hook.sh $D/ksud $D/magiskpolicy 2>/dev/null
echo running > $ST

kr=$(cat /proc/sys/kernel/kptr_restrict 2>/dev/null); kr=${kr:-2}
po=$(cat /proc/sys/kernel/panic_on_oops 2>/dev/null); po=${po:-1}
echo "panic_on_oops=$po -> 0; kptr_restrict=$kr -> 0"
echo 0 > /proc/sys/kernel/panic_on_oops 2>/dev/null
echo 0 > /proc/sys/kernel/kptr_restrict 2>/dev/null

KLN=$(grep -m1 ' T kallsyms_lookup_name$' /proc/kallsyms 2>/dev/null | cut -d' ' -f1)
echo "KLN=$KLN"

if ! grep -q '^kernelsu ' /proc/modules 2>/dev/null; then
  sv=$(cat /sys/module/module/parameters/sig_enforce 2>/dev/null)
  echo "sig_enforce=$sv"
  if [ "$sv" != "N" ] && [ "$sv" != "0" ]; then
    echo "!! sig_enforce not cleared, aborting"; echo sigfail > $ST; exit 1
  fi
  if [ ! -s $D/fake_ksyms.txt ]; then echo "!! fake_ksyms missing"; echo noksyms > $ST; exit 1; fi
  awk '
    NR==FNR { if ($1 != "0000000000000000") { if (!($3 in r)) r[$3]=$1
               k=$3; sub(/\$.*/, "", k); if (!(k in rs)) rs[k]=$1 }
             next }
    { out=$0
      if ($3 in r) { if (r[$3] != $1) d++; out=r[$3] " " $2 " " $3; o++ }
      else { k=$3; sub(/\$.*/, "", k)
             if (k in rs) { if (rs[k] != $1) d++; out=rs[k] " " $2 " " $3; o++ }
             else n++ }
      print out }
    END { printf "%d overlaid, %d kept-fake, %d drift\n", o, n, d+0 > "/data/local/tmp/ksu_fne/merge.stats" }
  ' /proc/kallsyms $D/fake_ksyms.txt > $D/fake_kallsyms
  echo "merge: $(cat $D/merge.stats 2>/dev/null)"
  mount --bind $D/fake_kallsyms /proc/kallsyms && echo "fake kallsyms bind-mounted"
  $D/magiskpolicy --apply $D/ksu_rules --live 2>&1; echo "magiskpolicy exit=$?"
  $D/kmsg_dumper $D/kmsg_cap.txt 2>$D/kmsg_dumper.err &
  KPID=$!
  sleep 1
  $D/load_ko $D/kernelsu.ko "kln=0x$KLN level=3 permissive=1 allow_shell=1"
  echo "ksu load rc=$?"
  sleep 2
  kill $KPID 2>/dev/null
  umount /proc/kallsyms 2>/dev/null
  if ! grep -q '^kernelsu ' /proc/modules 2>/dev/null; then
    echo "KSU NOT LOADED"; echo loadfail > $ST; tail -n 30 $D/kmsg_cap.txt; exit 1
  fi
fi
echo "KSU LOADED: $(grep '^kernelsu ' /proc/modules)"

echo "--- gidfix.ko ---"
if ! grep -q '^gidfix ' /proc/modules 2>/dev/null; then
  $D/load_ko $D/gidfix.ko "kln=0x$KLN"; echo "gidfix load rc=$?"
fi

echo "--- ksud install ---"
$D/ksud install > $D/stage_install.log 2>&1; echo "install exit=$?"
tail -n 20 $D/stage_install.log
ls -la /data/adb /data/adb/ksu /data/adb/ksu/bin 2>&1 | head -40

echo "--- ksud stages ---"
$D/ksud post-fs-data > $D/stage_postfs.log 2>&1; echo "post-fs-data exit=$?"
$D/ksud services > $D/stage_services.log 2>&1; echo "services exit=$?"
$D/ksud boot-completed > $D/stage_boot.log 2>&1; echo "boot-completed exit=$?"
tail -n 10 $D/stage_postfs.log $D/stage_services.log $D/stage_boot.log 2>/dev/null

echo "--- test su ---"
ls -la /data/adb/ksu/bin 2>&1
/data/adb/ksud su 0 id 2>&1 || /data/adb/ksu/bin/su 0 id 2>&1 || true
grep -aE 'rmo_gidfix|rmo_kln_probe|KernelSU' $D/kmsg_cap.txt 2>/dev/null | tail -n 25

echo "--- USB persist guard ---"
# Stable self-contained auto-ADB on RMO-AN00:
# 1) Settings.Global allow_charging_adb=1. Honor UsbDeviceManager starts with
#    mChargingOnlySelected=true; at boot completed its finishBoot() strips
#    "adb" unless allow_charging_adb=1 (or the function string contains
#    "manufacture"). This is why plain persist=adb disappeared after ~20s.
# 2) persist.sys.usb.config=mass_storage,adb. It has no "mtp" substring, so
#    Honor init's usb_config.cpp keeps sys.usb.set_default=false and init
#    brings up mass_storage,adb directly; mass_storage is also a non-ADB base
#    function, so UsbDeviceManager never collapses the gadget to "none".
# 3) Do NOT touch sys.usb.config here; changing it tears down the active gadget.
# The root child runs in u:r:kernel:s0; runcon into u:r:ksu:s0 is required
# because property_service/settings reject kernel-domain callers even when
# the normal /system/bin/su sees uid 0 and skips the domain transition.
if command -v runcon >/dev/null 2>&1; then
  runcon u:r:ksu:s0 sh -c 'setprop persist.sys.usb.config mass_storage,adb; setprop persist.sys.usb.rework true; settings put global allow_charging_adb 1; settings put global adb_enabled 1' 2>&1 || true
else
  setprop persist.sys.usb.config mass_storage,adb 2>&1 || true
  setprop persist.sys.usb.rework true 2>&1 || true
fi
sleep 1
if command -v runcon >/dev/null 2>&1; then
  AC=$(runcon u:r:ksu:s0 settings get global allow_charging_adb 2>/dev/null)
  AE=$(runcon u:r:ksu:s0 settings get global adb_enabled 2>/dev/null)
else
  AC=""; AE=""
fi
echo "usb persist guard done: sys.usb.config=$(getprop sys.usb.config) persist=$(getprop persist.sys.usb.config) rework=$(getprop persist.sys.usb.rework) allow_charging_adb=$AC adb_enabled=$AE boot=$(getprop sys.boot_completed)"

# Kill any KernelSU Manager process that was started before root; otherwise its UI
# can keep showing the pre-root "不支持" state until the app is force-stopped.
if command -v runcon >/dev/null 2>&1; then
  runcon u:r:ksu:s0 am force-stop me.weishu.kernelsu 2>&1 || true
fi

echo "$kr" > /proc/sys/kernel/kptr_restrict 2>/dev/null
echo "$po" > /proc/sys/kernel/panic_on_oops 2>/dev/null
echo ok > $ST
cp $L /sdcard/Download/honor-chain.log 2>/dev/null
echo "=== rmo chain end $(date) ==="
