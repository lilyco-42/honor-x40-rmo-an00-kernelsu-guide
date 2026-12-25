# RMO 5.4.295 的 TTY `su` / fd-wrapper 崩溃：定位、单指令热修与安装 APK

日期：2026-12-25
适用：HONOR X40（RMO-AN00），Android 13，内核 `5.4.295-qgki-g572a92298ad8`

## 结论

本仓库原来的 `deploy/kernelsu.ko`（SHA-256 `6d52e130…d0a3`）在真实 TTY 下执行一次普通
`su -c <cmd>` 就会触发内核 Oops → QCOM watchdog 重启，即使 `su -W` 可用。

根因不是缺少官方 KernelSU #3958 的“wrapper 文件引用平衡”补丁：原模块
`ksu_wrapper_open()` 在 `.text+0x6c98` 已经是 `bl fput`，该调用存在。真正的问题是
**这个 5.4 定制模块编译时使用的 `struct inode` 布局与手机运行内核不一致**：

| `struct inode` 字段 | 模块编译时假定 | RMO 5.4.295 实际 |
|---|---:|---:|
| `i_fop` | `0x178` | `0x170` |
| `i_flctx` | — | `0x178` |

`ksu_install_file_wrapper()` 在 `.text+0x5ad8` 的本意是
`wrapper_inode->i_fop = &ksu_file_wrapper_inode_fops`，但生成的 store 使用了偏移
`0x178`，实际改写了 `i_flctx`。接着用户态 `wrap_tty()` 关闭临时 fd 时，VFS 走
`filp_close → locks_remove_posix → posix_lock_inode`，把 `file_operations` 表当成
`file_lock_context`，对其首字段 `flc_lock` 调 `queued_spin_lock_slowpath`，向只读的
fops 表做原子写，最终内核 panic。

## 崩溃现场

最小复现（强制真实 PTY，不启动游戏、不运行游戏辅助脚本）：

```powershell
adb -s <target-serial> shell -t -t "su -c /data/local/tmp/probe_tty_su.sh"
```

修复前结果：ADB 在约 11 秒后以 255 退出并离线，手机自动重启，
`sys.resettype=abnormal:AP_S_PANIC`。新一轮 `last_kmsg` 中出现：

```text
KernelSU: sys_execve su found
KernelSU: ksu fd installed: 3 for pid 14816
Unable to handle kernel write to read-only memory ...
queued_spin_lock_slowpath+0xcc/0x2ac
posix_lock_inode+0x1d0/0xdcc
locks_remove_posix+0x154/0x2d0
filp_close+0x68/0xb4
__close_fd+0xc4/0xe4
__arm64_sys_close+0x18/0x44
Kernel panic - not syncing: Fatal exception
```

现场寄存器里传给 `queued_spin_lock_slowpath` 的锁地址等于该次启动内核的
`ksu_file_wrapper_inode_fops` 运行时地址（模块 `.rodata` 偏移 `0x5cd8`）；也就是说
原本应写进 `i_fop` 的指针确实出现在 `i_flctx` 中，而不是普通野指针。

## 定点修补

只改 `ksu_install_file_wrapper()` 的一条 ARM64 store 的立即数：

```text
ELF 文件偏移 0xCAD8（.text + 0x5AD8）
改前：e8 be 00 f9   str x8, [x23, #0x178]   // 错写到实际 i_flctx
改后：e8 ba 00 f9   str x8, [x23, #0x170]   // 写到实际 i_fop
```

- 原版：`deploy/kernelsu.ko`，447,416 字节，SHA-256 `6d52e13017a60461950dc599d8a0a26461880ccfe8ef44697b6944c67fb2d0a3`
- 修补版：`deploy/kernelsu-fdwrap-ifop-hotfix-v1.2.ko`，447,416 字节，SHA-256 `d3a664461c08a6fc3cd07ac58b35b6e816c2eff0b6237fab1237c401e08a2ad6`

修补版只比原版多一个字节的差异（上述指令的操作数）；没有关闭 fd-wrapper，没有改官方
#3958 的 `fput(orig_file)`、5.4 私有 anon inode 分配、SELinux SID 写入、版本、CFI 或其它逻辑。
可用 `tools/rmo-ksu-repair-apk/tools/repack.py` 从原版确定性重建并核对 SHA-256。

> 这是针对当前已发布模块和当前 RMO 5.4.295 内核的**二进制定点热修**，不是用完整 RMO
> 5.4.295 内核树重新编译的全量构建。长期更干净的做法是：使用手机实际导出的
> `kheaders`/配置编译，并在构建时确认 `offsetof(struct inode, i_fop) == 0x170`。
> 若适配者更新模块、源码或内核版本，不要按本文件偏移盲打补丁。

## 独立安装 APK

仓库附带签名安装器：`apks/RMO-KernelSU-Repair-v1.2.apk`

- 包名 `com.rmo.ksufdwrapfix`，versionName 1.2（versionCode 3），minSdk 23 / targetSdk 35
- SHA-256 `4fd2a647182239402dc94f792e09979ea9223723543c6c27c6b884e6f53b5e03`，271,169 字节
- 无 `INTERNET` 权限；修补版和原版模块均内嵌，不联网
- 回调检查型号、内核、当前模块哈希；原版备份后原子替换；提供恢复原版和重启按钮
- 完整可审源码在 `tools/rmo-ksu-repair-apk/`；APK 用自签名开发证书签名（证书 SHA-256
  `b8bdcd93e699b2b2d9db93e9a8660d33545536f78875fe7266c347839f99b954`），私钥未提交

### 首次使用的重要细节

该工具**只替换已经存在的临时 Root 加载链里的模块，不是一键 Root 工具**。目标手机必须已经
有可用的 RMO GhostLock 临时 Root 与 KernelSU。

实测此 RMO 5.4 端口上，未获授权的普通 App 看不到 `/system/bin/su`，且 KernelSU 默认
**不弹授权框**，所以新装 APK 后需要手动授权：

1. 安装并打开「KSU修复安装器」，确认界面显示 `RMO-AN00` / 当前内核 / `兼容：通过`。
2. 点「打开 KernelSU 管理器授权」。
3. 在 KernelSU 管理器的「超级用户」页找 `KSU修复安装器`（搜索 `ksufdwrapfix`）。
   若管理器进程是安装 APK 之前启动的，缓存里可能没有新应用：把管理器强行停止后重开，
   或在超级用户列表下拉刷新。
4. 点开 `KSU修复安装器` → 打开「超级用户」开关 → 返回安装器。
5. 点「安装 / 更新修复（需要临时 Root）」。成功后应显示 `磁盘上的模块：已修复`、哈希
   `d3a66446…a2ad6`，原版备份在 `/data/local/tmp/ksu_fne/kernelsu.ko.orig-v1`。
6. 点「重启手机（安装后）」→「立即重启」；重启后按原来的 Termux `reroot.sh` 恢复
   临时 Root，之后普通 TTY `su -c` 使用的就是修补版。

详细转发给使用者的文字见 `apks/RMO-KernelSU-Repair-v1.2-使用说明.txt`。

不使用 APK 时，也可以用已经根权限的 shell 直接把
`deploy/kernelsu-fdwrap-ifop-hotfix-v1.2.ko` 替换 `/data/local/tmp/ksu_fne/kernelsu.ko`
（先保留原版备份），然后重启/重新加载临时 Root。APK 安装脚本会做同样的哈希校验和备份。

## 验证摘要

在 HONOR X40（RMO-AN00，5.4.295-qgki-g572a92298ad8，Android 13，Manager/ksud 3.3.2 / 32767）上：

| 测试 | 修复前 | 修复后 |
|---|---|---|
| 强制真实 PTY，普通 `su -c` 探针 | ADB 255、11.2 秒后离线，`AP_S_PANIC` | 退出 0、0.4 秒返回；`uid=0`、`tty=/dev/pts/0`、`context=u:r:ksu:s0` |
| 连续 5 次 `su -c id`（真实 PTY） | 触发 fd-wrapper 崩溃路径 | 5/5 返回 uid 0，设备在线 |
| 从 `/proc/self/fd/0` 重开 wrapper 后关闭 | —— | 通过；fd0 仍为 `/dev/pts/0`，`stat -L` 为 `600 character device` |
| 普通非 PTY `adb shell su -c id` | 可用 | 可用 |
| APK 替换后再重启 | —— | APK 成功写入磁盘、重启按钮生效；重启后手动 Termux reroot 重新加载修补版，再次真实 PTY 回归通过 |
| 修补版加载后的 dmesg | 有 `Unable to handle` / `Kernel panic` | 无新的 Oops / panic |

说明：临时 Root 在重启后会消失，这是本仓库 GhostLock 方案本身的设计；本次测试按原仓库的
Termux 重获 Root 流程恢复后再验证。APK 的超级用户授权写入 KernelSU allowlist，重启恢复
Root 后仍保留。

## 参考

- 官方 KernelSU：[v3.3.2](https://github.com/tiann/KernelSU/releases/tag/v3.3.2)
- 官方 #3958 `kernel: Balance file references when reopening wrapped files`：
  <https://github.com/tiann/KernelSU/pull/3958>（原模块已含此 `fput`）
- RMO 指南：<https://github.com/lilyco-42/honor-x40-rmo-an00-kernelsu-guide>
