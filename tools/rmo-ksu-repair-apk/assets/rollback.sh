#!/system/bin/sh
# Restore the original RMO 5.4.295 kernelsu.ko.
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
D=/data/local/tmp/ksu_fne
MOD="$D/kernelsu.ko"
BACKUP="$D/kernelsu.ko.orig-v1"
ORIG_HASH=6d52e13017a60461950dc599d8a0a26461880ccfe8ef44697b6944c67fb2d0a3

if [ "$(id -u)" != 0 ]; then
    echo "需要 root" >&2
    exit 1
fi

cur=$(sha256sum "$MOD" | awk '{print $1}')
if [ "$cur" = "$ORIG_HASH" ]; then
    echo "ALREADY_ORIGINAL $cur"
    exit 0
fi

if [ -f "$BACKUP" ]; then
    SRC="$BACKUP"
elif [ -f "$HERE/kernelsu-original.ko" ]; then
    SRC="$HERE/kernelsu-original.ko"
elif [ -f "$HERE/../original/kernelsu.ko" ]; then
    SRC="$HERE/../original/kernelsu.ko"
else
    echo "找不到原版模块或设备内备份" >&2
    exit 1
fi

if [ "$(sha256sum "$SRC" | awk '{print $1}')" != "$ORIG_HASH" ]; then
    echo "回滚源哈希错误，拒绝执行" >&2
    exit 1
fi

TMP="$D/.kernelsu.ko.rollback-tmp.$$"
cp "$SRC" "$TMP"
chown shell:shell "$TMP" 2>/dev/null || true
chmod 0666 "$TMP"
mv -f "$TMP" "$MOD"

got=$(sha256sum "$MOD" | awk '{print $1}')
if [ "$got" != "$ORIG_HASH" ]; then
    echo "回滚后哈希校验失败" >&2
    exit 1
fi
echo "ROLLED_BACK $got"
echo "已恢复原版；重启后生效。"
