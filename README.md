# HONOR X40 (RMO-AN00) GhostLock 临时 Root + KernelSU 3.3.2 LKM 实战进度

本仓库记录在 **Bootloader 锁定状态** 下的 **HONOR X40 (`RMO-AN00`, MagicOS 7.1 / Android 13, Linux `5.4.295-qgki-g572a92298ad8`)** 上打通以下整套链路的实测过程、关键修复、可复现脚本与当前产物：

- **GhostLock 临时 Root**：W1（SELinux Permissive）+ W1b（关闭模块签名强制 `sig_enforce=N`）+ W2（`child uid=0`）在真机一次跑通。
- **KernelSU 3.3.2 / 32767 LKM**：用 Android Clang 11.0.2 针对 RMO 5.4.295 重新编译 `kernelsu.ko`，通过 `kln=` + fake kallsyms + `load_ko` 加载成功，`su` 可用。
- **KernelSU Manager 识别**：显示「工作中 [越狱模式]」，版本 `32767-7`。
- **软件部署**：KernelSU Manager、GKD v1.13.2、TelemetryCleaner v1.7、Shizuku、CorePatch 4.9、Hail v1.11.0、HMA v3.8.3 已安装；GKD 无障碍已授权并运行，TelemetryCleaner 已通过 Root 连接。
- **持久化 / 自动 Root（对比 iQOO Z5）**：Termux + Termux:Boot + Termux:Widget + RerootOneTap + 本地 ADB TCP `127.0.0.1:5555`。通过 `Settings.Global allow_charging_adb=1` + `persist.sys.usb.config=mass_storage,adb` 让开机后 ADB 自动保持在线；重启后 `Termux:Boot` 自动执行 `~/reroot.sh`，在本机依次完成 W1+W1b、W2 与 KernelSU 加载，无需电脑、无需拨号、无需 ProjectMenu。
- **TelemetryCleaner 附件**：仓库内附带用户提供的 `TelemetryCleaner-v1.7.apk`。

> 当前为 **Bootloader 锁定下的每 boot 自动恢复 Root**（非修改 boot 分区的传统永久 Root）：重启后 SELinux 先恢复 Enforcing、KernelSU 模块不在，但 Termux:Boot 会自动重新运行 GhostLock 并加载 KernelSU。APK 安装与 `/data/adb` 数据会保留。

---

## 0. 成品工具包下载（GitHub Release / 夸克网盘）

不想自己编译或逐个取文件，可直接下载已实测通过的 v1.0.2 发布包：

- **GitHub Release**：https://github.com/lilyco-42/honor-x40-rmo-an00-kernelsu-guide/releases/tag/v1.0.2
- **夸克网盘直链（永久、无提取码）**：https://pan.quark.cn/s/4fd535d41999

发布包内含：

- `honor-x40-rmo-an00-kernelsu-guide-v1.0.2.zip`（完整仓库快照，含最终自动 ADB 修复）
- `kernelsu.ko`（RMO 5.4.295 KernelSU 3.3.2 / 32767）
- `gidfix.ko`、`setmgr.ko`
- `ghostlock_rmo217`
- `TelemetryCleaner-v1.7.apk`
- `reroot.sh`（Termux 自动重获 Root 脚本）
- `chain_hook.sh`（KernelSU 加载与 USB 持久化守卫）
- `SHA256SUMS.txt`

---

## 1. 目标设备与环境

| 项目 | 实测值 |
|---|---|
| 机型 / 代号 | HONOR X40 (`RMO-AN00`) |
| 系统版本 | MagicOS 7.1 / Android 13 (SDK 33) |
| 内核版本 | `5.4.295-qgki-g572a92298ad8` (`aarch64`) |
| 内核编译选项 | `CONFIG_CFI_CLANG=y`, `CONFIG_CFI_CLANG_SHADOW=y`, `CONFIG_LTO_CLANG=y`, `CONFIG_MODVERSIONS=y`, `CONFIG_MODULE_SIG_FORCE=y`, `CONFIG_MODULE_SIG_ALL=y` |
| 栈保护 | 全局 `__stack_chk_guard`（非 per-task sysreg 形式） |
| Bootloader | Locked |
| 内核源码基线 | Honor holi 5.4.180 源码树（`Code_Opensource/kernel`，含 `blair/RMO` DTS）+ RMO 5.4.295 `config` / kheaders |
| 编译工具链 | Android Clang 11.0.2 (`clang-r383902b`) + LLD 11 |

---

## 2. 当前实测结果

### 2.1 GhostLock 临时 Root

- W1：`SELinux DISABLED`，`getenforce=Permissive`
- W1b：`SIG_ENFORCE DISABLED`，`/sys/module/module/parameters/sig_enforce=N`
- W2：`child uid = 0` / `child is root!` / `ROOT ACHIEVED`

### 2.2 KernelSU

```text
$ adb shell 'su 0 id'
uid=0(root) gid=0(root) groups=0(root) context=u:r:ksu:s0

$ adb shell 'su 0 /data/adb/ksud --version'
ksud 3.3.2 (uapi: 7)

$ adb shell 'su 0 /data/adb/ksud debug info'
version: 32767
flags: 0x5
uapi_version: 7
features: 0x7
lkm: true
late_load: true
runtime_mode: late-load
```

`/proc/modules` 中已加载：

```text
kernelsu 262144 1 - Live ...
gidfix   20480  0 - Live ...
setmgr   20480  0 - Live ...
```

KernelSU Manager 界面显示 **「工作中 [越狱模式]」**，版本 `32767-7`。

> **2026-12-25 补充：普通 TTY `su` 的 fd-wrapper 崩溃已定位，并提供独立热修。**
> 上面记录的 v1.0.2 原版 `deploy/kernelsu.ko`（SHA-256 `6d52e130…d0a3`）在真实 PTY 下执行
> 普通 `su -c` 会进入 fd-wrapper 路径并内核 panic。它已经包含官方 KernelSU #3958 的
> `fput(orig_file)`；本机定位到的真正原因是该定制模块编译时的 `struct inode` 布局与运行中
> RMO 5.4.295 不一致（模块把 `i_fop` 写到偏移 `0x178`，而实际 `0x178` 是 `i_flctx`）。
> 现已提供字节级定点修补后的模块及手机端安装 APK，**原版 `deploy/kernelsu.ko` 未改动**：
>
> - 安装 APK：[`apks/RMO-KernelSU-Repair-v1.2.apk`](apks/RMO-KernelSU-Repair-v1.2.apk)（SHA-256 `4fd2a647…5e03`）
> - 修补模块：[`deploy/kernelsu-fdwrap-ifop-hotfix-v1.2.ko`](deploy/kernelsu-fdwrap-ifop-hotfix-v1.2.ko)（SHA-256 `d3a66446…a2ad6`）
> - 根因、单指令补丁、APK 首次手动授权步骤与实测记录：[`docs/RMO-FDWRAP-IFOP-LAYOUT-HOTFIX.md`](docs/RMO-FDWRAP-IFOP-LAYOUT-HOTFIX.md) 和 [`apks/RMO-KernelSU-Repair-v1.2-使用说明.txt`](apks/RMO-KernelSU-Repair-v1.2-使用说明.txt)

### 2.3 持久化 / 自动 Root 实测

设备重启后无需连接电脑，`Termux:Boot` 自动完成整条链路：

```text
Termux:Boot (BOOT_COMPLETED)
  -> ~/.termux/boot/01-reroot.sh
  -> ~/reroot.sh
  -> Termux 内置 adb connect 127.0.0.1:5555
  -> /data/local/tmp/rmo217/e8_mh --write1   (W1 + W1b)
  -> /data/local/tmp/rmo217/e8_mh            (W2 + chain_hook)
  -> kernelsu.ko + gidfix.ko + ksud stages
```

实测证据（重启后）：
- ADB 全程在线：`sys.usb.config=mass_storage,adb`、`persist.sys.usb.config=mass_storage,adb`、`Settings.Global allow_charging_adb=1`
- `/data/data/com.termux/files/home/reroot-boot.log`：`KernelSU 临时 root 已就绪，请打开 KernelSU 管理器授权应用`
- `reroot.log`：`stage2 rc=0`、`success: kernelsu loaded, chain_status=ok`、`uid=0(root) gid=0(root) ... context=u:r:ksu:s0`
- `/proc/modules`：`kernelsu`、`gidfix` 已加载
- `chain.log`：`usb persist guard done: sys.usb.config=mass_storage,adb persist=mass_storage,adb ... allow_charging_adb=1 adb_enabled=1`
- KernelSU Manager 显示 **「工作中 [越狱模式]」**（见 `docs/evidence/ksu_after_autoboot.png`）

**Honor MagicOS 关键点 1（应用启动管理）**：必须在 `设置 > 应用 > 应用启动管理` 中把 `Termux`、`Termux:Boot`、`Termux:Widget` 改为 **手动管理**，并打开 **允许自启动 / 允许关联启动 / 允许后台活动**；否则系统不会把 `BOOT_COMPLETED` 交给 Termux:Boot（实测未设置时 `reroot-boot.log` 不会产生）。

**Honor MagicOS 关键点 2（USB 自动 ADB）**：
- Honor `UsbDeviceManager` 的 `UsbHandler` 初始化时 `mChargingOnlySelected=true`；`finishBoot()` 会在 `BOOT_COMPLETED` 调用 `setEnabledFunctions(0)`，当 `isChargingOnly()` 为真时把 `adb`/`hdb` 从函数列表里剥掉。设置 `settings put global allow_charging_adb 1` 后 `isChargingOnly()` 为假，`adb` 不再被剥离。
- Honor `init` 的 `usb_config.cpp` 会处理 `persist.sys.usb.config`：包含 `mtp` 时置 `sys.usb.set_default=true`，开机被默认 `hisuite,mtp,mass_storage` 覆盖；`manufacture,adb` 会被当成工厂模式重置。最终采用 `persist.sys.usb.config=mass_storage,adb`（不含 `mtp`，且带非 ADB 基础功能），`sys.usb.set_default=false`，由 init 直接拉起 ADB。
- 不能在已运行 adbd 时再改 `sys.usb.config`，否则会拆掉正在使用的 USB gadget；`chain_hook.sh` 只写持久属性与 setting，不碰当前 `sys.usb.config`。
- 根子进程在 `u:r:kernel:s0`，直接 `setprop`/`settings` 会被 property_service 拒绝；`chain_hook.sh` 用 `runcon u:r:ksu:s0 sh -c ...` 进入 ksu 域后再写，因此每次重启都会重新钉住 `allow_charging_adb=1`、`persist.sys.usb.config=mass_storage,adb`、`persist.sys.usb.rework=true`。
- KernelSU Manager 若在 root 完成前已经启动过，界面可能缓存「不支持」状态；`chain_hook.sh` 在 root 完成后会 `am force-stop me.weishu.kernelsu`，下次打开 Manager 重新查询即可显示「工作中 [越狱模式]」。

### 2.4 已安装软件

| 应用 | 包名 | 状态 |
|---|---|---|
| KernelSU Manager | `me.weishu.kernelsu` | v3.3.2 / 32767，已识别 Root |
| GKD | `li.songe.gkd` | v1.13.2，无障碍服务已授权并运行 |
| TelemetryCleaner | `com.eynnzerr.telemetrycleaner` | v1.7，Root 已连接，检测到 3 个遥测组件 |
| Shizuku | `moe.shizuku.privileged.api` | 已通过 Root 启动服务 |
| CorePatch | `com.coderstory.toolkit` | v4.9，已安装（需 LSPosed/Vector 激活） |
| Hail | `com.aistra.hail` | v1.11.0，已安装（需 LSPosed/Vector 激活） |
| Hide My Applist | `com.tsng.hidemyapplist` | v3.8.3，已安装（需 LSPosed/Vector 激活） |
| Termux | `com.termux` | 0.118.3，内置 `android-tools` + `adb`，用于本机自动重获 Root |
| Termux:Boot | `com.termux.boot` | 0.8.1，开机自动执行 `~/.termux/boot/01-reroot.sh` |
| Termux:Widget | `com.termux.widget` | 0.15.0，桌面快捷方式 `~/.shortcuts/Reroot.sh` |
| 一键Root | `com.lyco.reroot` | RerootOneTap，手动一键触发 Termux `reroot.sh` |

> Zygisk / LSPosed 框架尚未激活，因此 CorePatch / Hail / HMA 目前仅安装、未生效。

---

## 3. 关键技术点与修复

### 3.1 W1 中段暂停：`GL_MMAP_HOLD=1`

原 W1 在 MCAST stamp 后等 waiter 回用户态再 punch，期间 waiter 内核栈上的 stale `rt_waiter` 会被深栈路径覆写。修复：

- 源缓冲区放在两页 mmap 的页尾 256 字节处，第 2 页不 touch；
- helper 线程对 50,000 个 VMA 做 `mprotect`，持 `mmap_write_lock` 约 20~30ms；
- waiter 在 `do_ip_setsockopt` 的 `copy_from_user` 拷完前 256 字节后于第 2 页 fault 阻塞在 `mmap_lock` 上，consumer 在其仍阻塞内核时完成 punch。

### 3.2 避开 `do_ip_setsockopt` 栈 canary：改用 ping socket

UDP carrier 多一层 `udp_setsockopt(0x10)`，导致 `waiter->deadline` 写落在 `do_ip_setsockopt` 栈 canary 上。改用：

```c
socket(AF_INET, SOCK_DGRAM, IPPROTO_ICMP)
```

`ping_prot.setsockopt = ip_setsockopt`（少 0x10 帧），`copy base = S - 0x250`，`X = copy + 0xB0`，即 **`MCAST_SHIFT=22`**；完整 waiter（含 prio/deadline）在前 256 字节内，canary 不受影响。

### 3.3 RMO KernelSU 模块构建

- 内核树：`~/.buildtmp/honor-x40/ksu-rmo/kernel`（holi 5.4.180 源码 + `config-rmo-an00.txt`）
  - `Makefile`：`SUBLEVEL = 295`
  - `.config`：`CONFIG_LOCALVERSION="-qgki-g572a92298ad8"`，关闭 `CONFIG_LOCALVERSION_AUTO`
- KernelSU 源码：`vivo/work/ksu_z5/ksu11/src/kernel`（带 5.4 `sucompat.c` execve 修复）+ 补齐 `src/uapi`
- 工具链：Android Clang 11.0.2 / LLD 11
- 产物 `deploy/kernelsu.ko`：
  - `vermagic=5.4.295-qgki-g572a92298ad8 SMP preempt mod_unload modversions aarch64`
  - 已用 `empty_versions.py` 清空 `__versions`，绕过 MODVERSIONS CRC
  - 157 个未定义符号全部由 RMO kallsyms 解析

### 3.4 `gidfix.ko`

W2 副写会把 `init_cred->gid` 改成 `2692265856`（`0xA078B770` 样式），导致 `id` 报 `gid ... No such file or directory`。`gidfix.ko` 在模块加载后通过 `kallsyms_lookup_name("init_cred")` 把 `gid/sgid/egid/fsgid` 修复为 0，并修复被污染的 `suid`。

### 3.5 `setmgr.ko`

当前这次启动中，Manager APK 是在 `kernelsu.ko` 加载 **之后** 才安装的，模块初始化执行 `track_throne(false)` 时 `/data/system/packages.list` 里还没有 Manager，导致 `ksu_manager_appid=-1`，Manager 显示「不支持」。`setmgr.ko` 通过 `kallsyms_lookup_name` 找到 `ksu_set_manager_appid` 并调用，将其设为 `10073`。

> 下次开机重新加载 `kernelsu.ko` 时 Manager 已经安装，`track_throne(false)` 会自动识别，不再需要 `setmgr.ko`。

### 3.6 加载链

`chain_hook.sh` 在 root child 中执行：

1. 设置 `panic_on_oops=0`、`kptr_restrict=0`
2. 用 `fne_syms.txt` + `slide.txt` 生成运行时 fake kallsyms，并与真实 `/proc/kallsyms` 合并
3. `mount --bind fake_kallsyms /proc/kallsyms`
4. `magiskpolicy --apply ksu_rules --live`
5. `load_ko kernelsu.ko "kln=0x... level=3 permissive=1 allow_shell=1"`
6. `load_ko gidfix.ko "kln=0x..."`
7. `ksud install` + `post-fs-data` / `services` / `boot-completed`（加载链使用已验证的 `ksud 3.3.0`，Manager 首次打开后会自行把 `/data/adb/ksud` 更新到 3.3.2）

---

## 4. 仓库结构

```text
.
├── README.md
├── apks/
│   ├── TelemetryCleaner-v1.7.apk
│   ├── RMO-KernelSU-Repair-v1.2.apk            # fd-wrapper 热修安装器（v1.2）
│   └── RMO-KernelSU-Repair-v1.2-使用说明.txt
├── deploy/
│   ├── kernelsu.ko                 # RMO 5.4.295 KernelSU 3.3.2 模块
│   ├── kernelsu-fdwrap-ifop-hotfix-v1.2.ko      # i_fop 布局修正后的模块（原版未覆盖）
│   ├── gidfix.ko                   # init_cred gid 修复模块
│   ├── setmgr.ko                   # 现场设置 Manager appid（仅首次安装 Manager 后需要）
│   ├── klnprobe.ko / probe.ko      # 加载链诊断模块
│   ├── chain_hook.sh               # root child 加载链
│   ├── ksu_rules                   # KernelSU sepolicy 规则
│   ├── ksud / magiskpolicy         # KernelSU / Magisk 用户态工具
│   ├── load_ko / kmsg_dumper       # 模块加载与 kmsg 采集工具
│   ├── fne_syms.txt.gz             # RMO 符号表（解压后为 fne_syms.txt）
│   ├── ghostlock_rmo217            # 实测通过版 GhostLock 二进制
│   └── ghostlock_rmo217_chain      # 当前源码构建（已含 chain 启动补丁）
├── ghostlock/                      # GhostLock RMO 工作源码
├── modules/
│   ├── gidfix/                     # gidfix.ko 源码
│   └── setmgr/                     # setmgr.ko 源码
├── patches/
│   └── ghostlock-rmo217-mmaphold.patch
├── termux/
│   ├── reroot.sh                   # Termux 本机自动重获 root 主脚本
│   ├── 01-reroot.sh                # ~/.termux/boot/ 开机自启入口
│   ├── Reroot.sh                   # ~/.shortcuts/ 桌面快捷方式
│   └── termux.properties           # allow-external-apps=true
├── scripts/
│   ├── deploy-device.sh
│   ├── stage1-w1.sh
│   ├── stage2-w2.sh
│   ├── setup-persistent-root.sh    # 部署 Termux/Boot/本地 ADB 持久化
│   └── verify-device.sh
├── tools/
│   └── rmo-ksu-repair-apk/                     # 安装器 APK 源码（无签名私钥）
└── docs/
    ├── RMO217-WORKING.md
    ├── RMO-FDWRAP-IFOP-LAYOUT-HOTFIX.md       # fd-wrapper 崩溃根因/热修/验证
    └── evidence/
```

---

## 5. 使用步骤

> 环境：Linux + `adb`；设备已开启 USB 调试。可通过 `ADB_SERIAL=序列号` 指定设备。

### 5.1 推送部署文件

```bash
./scripts/deploy-device.sh
```

会把 `deploy/` 推到 `/data/local/tmp/ksu_fne/`，把 GhostLock 推到 `/data/local/tmp/rmo217/e8_mh`，解压 `fne_syms.txt` 并补齐执行权限。

### 5.2 阶段一：W1 + W1b

**每次重启后执行一次**：

```bash
./scripts/stage1-w1.sh
```

预期输出：

```text
SELinux DISABLED
SIG_ENFORCE DISABLED (unsigned modules loadable)
enforce=Permissive
sig_enforce=N
```

### 5.3 阶段二：W2 + KernelSU 加载

在 **同一 boot、新进程** 中执行：

```bash
./scripts/stage2-w2.sh
```

预期：`child uid = 0`、`KSU LOADED`、`kernelsu` 出现在 `/proc/modules`、`chain_status=ok`。

> 不要在已经加载 `kernelsu` 的同一 boot 中重复跑 W2：残留 parked waiter 与 KernelSU hook 可能导致内核崩溃重启。恢复后按「阶段一 → 阶段二」重新来一遍即可。

### 5.4 验证

```bash
./scripts/verify-device.sh
```

预期 `uid=0(root) ... context=u:r:ksu:s0`，`ksud 3.3.2 (uapi: 7)`，Manager/GKD/TelemetryCleaner 等包存在。

### 5.5 持久化 / 开机自动 Root（类似 iQOO Z5）

先保证当前已 root，然后执行：

```bash
TERMUX_APK=/path/termux-app.apk \
TERMUX_BOOT_APK=/path/termux-boot.apk \
TERMUX_WIDGET_APK=/path/termux-widget.apk \
REROOT_APK=/path/RerootOneTap.apk \
./scripts/setup-persistent-root.sh
```

脚本会安装/配置 Termux 套件、生成并授权 Termux ADB key、部署 `~/reroot.sh` 与 `~/.termux/boot/01-reroot.sh`、安装 Termux `android-tools` 并升级 `libc++`、设置 `persist.adb.tcp.port=5555`，并写入自动 ADB 所需的关键配置：

```bash
settings put global allow_charging_adb 1
settings put global adb_enabled 1
setprop persist.sys.usb.config mass_storage,adb
setprop persist.sys.usb.rework true
```

`chain_hook.sh` 在每次 root 完成后也会用 `runcon u:r:ksu:s0` 再钉一次这些值，避免系统把 `allow_charging_adb` 或 USB 配置改回去。

然后必须在手机上设置：

> **设置 > 应用 > 应用启动管理** → 将 **Termux / Termux:Boot / Termux:Widget** 改为 **手动管理**，打开 **允许自启动、允许关联启动、允许后台活动**。

之后重启即可自动恢复 Root。也可安装 `com.lyco.reroot`（一键Root）或把 `~/.shortcuts/Reroot.sh` 放到 Termux:Widget 桌面快捷方式手动一键触发。

---

## 6. KernelSU 模块构建摘要

```bash
export PATH=/path/to/clang-r383902b/bin:$PATH
cd /path/to/kernel-5.4-tree
make ARCH=arm64 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm \
  OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip \
  HOSTCC=clang HOSTCXX=clang++ CROSS_COMPILE=aarch64-linux-gnu- \
  LLVM=1 LLVM_IAS=1 modules_prepare -j$(nproc)

K=/path/to/ksu-src/kernel
make ARCH=arm64 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm \
  OBJCOPY=llvm-objcopy OBJDUMP=llvm-objdump STRIP=llvm-strip \
  HOSTCC=clang HOSTCXX=clang++ CROSS_COMPILE=aarch64-linux-gnu- \
  LLVM=1 LLVM_IAS=1 M=$K CONFIG_KSU=m KSU54_KSU_VERSION=32767 modules
```

构建后：

```bash
python3 empty_versions.py kernelsu.ko kernelsu.novers.ko
llvm-strip --strip-debug -o deploy/kernelsu.ko kernelsu.novers.ko
```

详细记录见 [docs/RMO217-WORKING.md](docs/RMO217-WORKING.md)。

---

## 7. TelemetryCleaner 附件

仓库内已附 `TelemetryCleaner v1.7`：

- 文件：[apks/TelemetryCleaner-v1.7.apk](apks/TelemetryCleaner-v1.7.apk)
- 包名：`com.eynnzerr.telemetrycleaner`，versionCode `10`，minSdk 28，targetSdk 37
- SHA-256：`04eefc57c6c13f1d6bcbe93d3d0b7ab0131dab7cdede052682cdc02448e3c287`
- 授权方式：授予 Shizuku 或 KernelSU Root；本机实测通过「使用 Root」连接，界面显示「Root 已连接」，检测到 3 个已安装遥测组件。

```bash
adb install -r apks/TelemetryCleaner-v1.7.apk
```

---

## 8. 故障恢复

- 本方案不写 `boot` / `system` / `vendor` 分区，强制重启后即回到原厂 Enforcing 状态。
- 若重启后 ADB 不在线：先确认 `settings get global allow_charging_adb` 为 `1`、`getprop persist.sys.usb.config` 为 `mass_storage,adb`；不要设成 `adb`（框架会把配置折叠成 `none`，USB 直接消失）或 `mtp,adb`（会被 Honor init 重置成默认 hisuite）。
- 若误改 USB 配置导致只有 MTP/Mass Storage：可在主机端运行 `python3 scripts/honor-switch14.py`（对荣耀 VID/PID `339b:107d` 发 vendor control request `bmRequestType=0xC0, bRequest=0xA5, wValue=0x000E`），触发 `HW_USB_PORT_SWITCH=14` 恢复 `manufacture,adb`，再运行 `scripts/setup-persistent-root.sh` 修回 `mass_storage,adb`。日常使用本方案不需要 ProjectMenu。
- 若 `kernelsu.ko` 加载失败，保持 Permissive 状态并查看 `/data/local/tmp/ksu_fne/chain.log`、`kmsg_cap.txt`。W2 是概率性内核利用；极少数情况下某次 boot 可能触发内核重启，设备会自动重启，Termux:Boot 会在下一次 boot 重新执行 `reroot.sh`。

---

## 9. 参考与致谢

| 项目 | 地址 | 用途 |
|---|---|---|
| KernelSU | https://github.com/tiann/KernelSU | KernelSU 3.3.2 核心与 `ksud` |
| GhostLock | https://github.com/R0rt1z2/GhostLock | 临时提权基础引擎 |
| iQOO Z5 指南 | https://github.com/lilyco-42/iqoo-z5-pd2148-kernelsu-guide | 5.4 LKM / sucompat 修复与部署参考 |
| Magisk | https://github.com/topjohnwu/Magisk | `magiskpolicy` / sepolicy 工具 |
| GKD | https://github.com/gkd-kit/gkd | 规则化跳广告与界面自动化 |
| Shizuku | https://github.com/RikkaApps/Shizuku | 特权 API 服务 |

---

## 10. 联系方式

- **QQ**：`1957374829`
- **QQ 群**：
  - Lilyco 开发交流群：`1007404002`
  - Lilyco 粉丝群 3：`1025622267`
  - Lilyco 卫戍协议群 2：`1105522922`
- **X (Twitter)**：[@lilyco42_42](https://x.com/lilyco42_42)
- **微信 (WeChat)**：`lilyco42`
- **Telegram**：[@Goth_DongHaitang](https://t.me/Goth_DongHaitang)
- **Discord**：[discord.gg/jkZSVqbCJ](https://discord.gg/jkZSVqbCJ)

---

> **免责声明**：本仓库仅记录个人自有设备上的 Android 内核模块调试、临时 Root 与系统定制技术研究过程，除用户自行提供的 `TelemetryCleaner-v1.7.apk` 外，不含任何受版权保护的第三方闭源 APK 或私有密钥。请仅在个人自有设备与合法合规场景下测试使用。
