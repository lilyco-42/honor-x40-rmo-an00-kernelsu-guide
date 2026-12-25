#!/system/bin/sh
# Install the RMO 5.4.295 fd-wrapper layout hotfix.
# Runs on the phone as root; the Windows helper invokes it via su -W.
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
if [ -f "$HERE/kernelsu.ko" ]; then
    SRC="$HERE/kernelsu.ko"
elif [ -f "$HERE/../module/kernelsu.ko" ]; then
    SRC="$HERE/../module/kernelsu.ko"
else
    echo "找不到修补后的 kernelsu.ko" >&2
    exit 1
fi

D=/data/local/tmp/ksu_fne
MOD="$D/kernelsu.ko"
BACKUP="$D/kernelsu.ko.orig-v1"
ORIG_HASH=6d52e13017a60461950dc599d8a0a26461880ccfe8ef44697b6944c67fb2d0a3
NEW_HASH=d3a664461c08a6fc3cd07ac58b35b6e816c2eff0b6237fab1237c401e08a2ad6

if [ "$(id -u)" != 0 ]; then
    echo "需要 root（本机可用 su -W 执行安装）" >&2
    exit 1
fi

if [ ! -f "$D/chain_hook.sh" ] || [ ! -f "$MOD" ]; then
    echo "未找到 /data/local/tmp/ksu_fne/chain_hook.sh 或 kernelsu.ko，拒绝安装" >&2
    exit 1
fi

got_src=$(sha256sum "$SRC" | awk '{print $1}')
cur=$(sha256sum "$MOD" | awk '{print $1}')

if [ "$got_src" != "$NEW_HASH" ]; then
    echo "安装包内模块哈希错误: $got_src" >&2
    exit 1
fi
if [ "$cur" = "$NEW_HASH" ]; then
    echo "ALREADY_INSTALLED $cur"
    exit 0
fi
if [ "$cur" != "$ORIG_HASH" ]; then
    echo "当前模块不是已知 RMO 原版，拒绝覆盖: $cur" >&2
    exit 1
fi

if [ -f "$BACKUP" ]; then
    if [ "$(sha256sum "$BACKUP" | awk '{print $1}')" != "$ORIG_HASH" ]; then
        echo "已有原版备份哈希异常，拒绝继续" >&2
        exit 1
    fi
else
    cp -p "$MOD" "$BACKUP"
    if [ "$(sha256sum "$BACKUP" | awk '{print $1}')" != "$ORIG_HASH" ]; then
        echo "创建原版备份失败" >&2
        exit 1
    fi
fi

TMP="$D/.kernelsu.ko.fdwrap-tmp.$$"
cp "$SRC" "$TMP"
chown shell:shell "$TMP" 2>/dev/null || true
chmod 0666 "$TMP"
mv -f "$TMP" "$MOD"

got=$(sha256sum "$MOD" | awk '{print $1}')
if [ "$got" != "$NEW_HASH" ]; then
    echo "安装后哈希错误，自动恢复原版" >&2
    cp -p "$BACKUP" "$MOD"
    exit 1
fi

echo "HOTFIX_INSTALLED $got"
echo "原版备份: $BACKUP"
echo "重启后生效。"
