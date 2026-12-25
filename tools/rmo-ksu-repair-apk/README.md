# RMO KernelSU Repair APK

Native Android installer for the HONOR X40 (RMO-AN00) KernelSU fd-wrapper hotfix.

- APK: [`apks/RMO-KernelSU-Repair-v1.2.apk`](../../apks/RMO-KernelSU-Repair-v1.2.apk)
- package: `com.rmo.ksufdwrapfix`
- version: `1.2` (versionCode 3), minSdk 23, targetSdk 35
- permissions: none (no INTERNET permission)
- signed v1 + v2 + v3 with a self-signed RSA-2048 development certificate (private key is not committed)
- signer certificate SHA-256: `b8bdcd93e699b2b2d9db93e9a8660d33545536f78875fe7266c347839f99b954`

## Functional flow

1. The activity shows the actual model/kernel and reads `/data/local/tmp/ksu_fne/kernelsu.ko` (world-readable) to show original/fixed/unknown state.
2. "打开 KernelSU 管理器授权" launches `me.weishu.kernelsu`.
3. "安装 / 更新修复" copies the embedded payload to app-private storage and runs
   `/system/bin/su -W -c "sh <filesDir>/payload/install.sh"`.
4. The device script checks UID and exact original/fixed hashes, keeps an original backup, atomically replaces the module, and verifies the result.
5. "恢复原版模块" uses the backup (or embedded original) and verifies the original hash.
6. "重启手机" asks for confirmation and then invokes `su -W -c reboot`.

The embedded payload is byte-identical to the verified hotfix release:

| asset | SHA-256 |
|---|---|
| `assets/kernelsu.ko` | `d3a664461c08a6fc3cd07ac58b35b6e816c2eff0b6237fab1237c401e08a2ad6` |
| `assets/kernelsu-original.ko` | `6d52e13017a60461950dc599d8a0a26461880ccfe8ef44697b6944c67fb2d0a3` |

## Important KernelSU authorization detail

On the tested RMO 5.4.295 port, an ungranted app cannot see `/system/bin/su`; KernelSU also does not show a grant prompt. After installing this APK:

1. Open KernelSU Manager (or the app's authorization button).
2. Superuser tab → refresh/restart Manager if the new app is not listed → search `KSU修复安装器`/`ksufdwrapfix`.
3. Open the app entry and enable the Superuser switch.
4. Return to the installer and tap install.

The grant persists in KernelSU's allowlist. During the build test, after the APK installed the module and rebooted the phone, root was restored through the existing Termux reroot flow and the patched module loaded again.

## Build (manual, no Gradle dependencies)

The APK was built with OpenJDK 21 and Android command-line tools platform 35/build-tools 35.0.0:

```powershell
javac -encoding UTF-8 -source 8 -target 8 -Xlint:-options `
  -bootclasspath android.jar -d build\classes src\com\rmo\ksufdwrapfix\MainActivity.java
jar cf build\classes.jar -C build\classes .
d8 --lib android.jar --min-api 23 --output build\dex build\classes.jar
aapt2 compile --dir res -o build\compiled-res.zip
aapt2 link -o build\unaligned.apk -I android.jar --manifest AndroidManifest.xml `
  -R build\compiled-res.zip -A assets --java build\gen --auto-add-overlay
jar uf build\unaligned.apk -C build\dex classes.dex
zipalign -f -p 4 build\unaligned.apk build\aligned.apk
apksigner sign --ks <your-keystore.jks> --ks-key-alias <your-alias> `
  --out RMO-KernelSU-Repair-v1.2.apk build\aligned.apk
```

`tools/make_icon.py` generated the launcher icon. `tools/repack.py` deterministically
rebuilds the corrected module from the shipped original and checks both SHA-256 hashes.

## On-device verification performed

- original module on disk → open APK → install button → disk SHA-256 becomes `d3a66446…a2ad6`; original backup created and verified.
- APK "reboot" confirmation actually rebooted the phone.
- after reboot root was restored through the existing Termux reroot flow; `/proc/modules` shows `kernelsu` Live and disk remains the fixed hash.
- forced real PTY `su -c` after that boot returned `uid=0(root)`, `tty=/dev/pts/0`, `context=u:r:ksu:s0`; device stayed online and uptime continued.
- APK v1.2 carries no INTERNET permission and all module bytes are bundled (no download required).

The installer never grants itself root. It can only succeed after the target has working temporary KernelSU root and the user enables this app in KernelSU Manager's Superuser page.
