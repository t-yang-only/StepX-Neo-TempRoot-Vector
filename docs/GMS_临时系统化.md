# GMS / Play 商店临时系统化（会话内有效）

> **状态**：在 `PZ261A` / Android 16（SDK 36）/ 临时 KernelSU root 下实机验证。
> **性质**：与临时 root 相同，**仅当前开机有效**；冷重启后 root 与 GMS 一起还原。
> **不分发**：GMS / MindTheGapps 等第三方载荷受各自版权与许可约束，本仓库不收录 APK、zip 或下载镜像；请自行取得并自行承担账号、地区与合规风险。
> **范围**：仅限你本人拥有并有权处置的设备。不要用于他人设备、受管设备、租赁设备或商业代操作。
>
> **来源**：本方法整理自 [TianSC7/StepX-Neo-TempRoot-Vector · docs/gms-temporary-play-store](https://github.com/TianSC7/StepX-Neo-TempRoot-Vector/tree/docs/gms-temporary-play-store)（commit `85e663b9ca5d64ae0e06250e66aee1f2f48238b0`，GPL-2.0）。§7 为本机补充，未改变上游方法的署名。

## 1. 为什么需要 overlay，而不是直接安装 APK

Google 的 `GmsCore`、`Phonesky`、`GoogleServicesFramework`、`GooglePartnerSetup` 需要以 **系统 priv-app** 的身份被 PackageManager 扫描，才能获得系统签名位置、privapp 权限与 Play 商店的组件可见性。普通 `adb install` 落在 `/data/app`，缺少这些条件，商店通常打不开或登录失败。

本方案不修改任何分区，而是：

1. 把用户自备的 MindTheGapps 载荷放进 **tmpfs**（不能直接放在 `/data`，原因见 §4）；
2. 用只读 overlayfs 把载荷的 `product/`、`system_ext/` 合并到 `/product`、`/system_ext` 的视图上；
3. 只重启 zygote，让 PackageManagerService 重新扫描系统应用；
4. 冷重启后 tmpfs 与 overlay 消失，系统恢复原状。

## 2. 前置条件

- 已按本仓库流程取得**当前开机有效**的临时 root：`su -c id` 返回 `uid=0(root) context=u:r:ksu:s0`。
- 设备为 `PZ261A` / Android 16 / arm64；其它机型或增量版本不要照搬。
- 自备 **MindTheGapps 16.0.0 arm64** 或同 Android 16 / arm64 的 GMS 载荷；本仓库验证使用的是：
  - `MindTheGapps-16.0.0-arm64-20261023_034858.zip`
  - SHA-256：`6929593937cd85541228e4e5db9cbb5455338bf33c75eabf610de632ac155810`
- 设备至少有约 **1.5 GB 可用内存**给 tmpfs（脚本默认 `size=1500m`，可用 `GMSPAY_SIZE` 覆盖）。
- 已准备音频 HAL 规避补丁：本机任何用户态框架重启都会拖死 `audiohalservice.qti`，重启 zygote 前先运行 `scripts/audio_softreboot_fix.sh`（见 [AUDIO_HAL_软重启修复.md](AUDIO_HAL_软重启修复.md)）。
- 网络可访问 Google 登录与商店端点；大陆网络下需要让 `accounts.google.com`、`*.gstatic.com`、`*.googleapis.com`、`android.clients.google.com`、`play.googleapis.com` 等走可用境外节点。仅能打开 `www.google.com` 网页不代表 Play 能登录。

## 3. 载荷目录布局

把 MindTheGapps zip 解压后，取出其中的模块目录，整理成如下结构（不同版本的文件名可能略有差异，但 `product/` 与 `system_ext/` 两个顶层目录必须存在）：

```text
gms-payload/
  product/
    priv-app/
      GmsCore/GmsCore.apk
      Phonesky/Phonesky.apk
      GooglePartnerSetup/GooglePartnerSetup.apk
    etc/permissions/*.xml
  system_ext/
    priv-app/
      GoogleServicesFramework/GoogleServicesFramework.apk
    etc/permissions/*.xml
```

推送前先在本机确认关键文件存在：

```sh
test -f gms-payload/product/priv-app/GmsCore/GmsCore.apk
test -f gms-payload/product/priv-app/Phonesky/Phonesky.apk
test -f gms-payload/product/priv-app/GooglePartnerSetup/GooglePartnerSetup.apk
test -f gms-payload/system_ext/priv-app/GoogleServicesFramework/GoogleServicesFramework.apk
```

## 4. 三个关键点（缺一即失败或卡开机）

### 4.1 lowerdir 不能放在 `/data`

本机 `/data` 是 f2fs，大小写不敏感；overlayfs 会报：

```text
case-insensitive capable filesystem ... not supported
```

因此必须把载荷复制到 **tmpfs**，再以 tmpfs 目录作为 lowerdir：

```sh
mount -t tmpfs -o size=1500m tmpfs /data/local/tmp/gmspay
cp -a /data/local/tmp/gms-payload/product /data/local/tmp/gms-payload/system_ext /data/local/tmp/gmspay/
chcon -R u:object_r:system_file:s0 /data/local/tmp/gmspay/product /data/local/tmp/gmspay/system_ext
```

本机是把载荷叠加到现有 `/product` 视图上，所以 `lowerdir` 至少给两层：`<tmpfs>/product` 与 `/product`；只给载荷目录会丢掉原系统内容。

### 4.2 先修音频 HAL，再重启 zygote

直接 `setprop ctl.restart zygote` 会让 `audiohalservice.qti` 在启动时崩溃循环，`system_server` 卡在 `AudioService`，表现为永远 BOOTING、无 SystemUI。先运行：

```sh
sh scripts/audio_softreboot_fix.sh
```

脚本把 `agmservice` / `palservice` 的 `mandatory` 改成 `false`，用 bind-mount 覆盖 `/vendor/etc/audio/vendor_audio_interfaces.xml`，不改分区，冷启动自动还原。

### 4.3 用 `ctl.restart zygote`，不要用 `stop; start`

`stop; start` 会连带重启厂商 HAL，更容易触发上面的音频崩溃。只重启 zygote 才能让 PMS 重扫系统应用：

```sh
setprop ctl.restart zygote
```

等待约 1–2 分钟，让系统完成重启与包扫描。

## 5. 执行

```sh
# 1) 推送载荷（示例路径，按实际解压目录调整）
adb push gms-payload /data/local/tmp/gms-payload

# 2) 挂载 tmpfs + overlay
adb shell su -c 'sh /data/local/tmp/gms_up.sh /data/local/tmp/gms-payload'

# 3) 先修音频 HAL
adb shell su -c 'sh /data/local/tmp/audio_softreboot_fix.sh'

# 4) 只重启 zygote
adb shell su -c 'setprop ctl.restart zygote'
```

仓库内脚本为 [`scripts/gms_up.sh`](../scripts/gms_up.sh)；它只做挂载与 SELinux 标签，不下载、不包含任何 GMS 二进制。运行前把脚本推到设备并 `chmod 755`，或用 `adb shell su -c 'sh -s' < scripts/gms_up.sh` 的方式投递。

## 6. 验证

zygote 重启完成后：

```sh
adb shell 'getprop sys.boot_completed'          # 1
adb shell 'pm path com.google.android.gms'      # /product/priv-app/GmsCore/GmsCore.apk
adb shell 'pm path com.android.vending'         # /product/priv-app/Phonesky/Phonesky.apk
adb shell 'pm path com.google.android.gsf'
adb shell 'pm path com.google.android.partnersetup'
adb shell 'cmd package resolve-activity --brief com.android.vending'
```

本机实测结果（MindTheGapps 16.0.0 arm64）：

| 包 | 版本 |
|---|---|
| `com.google.android.gms` | `25.38.30 (260400-807569344)` |
| `com.android.vending` | `45.7.17-31 [0] [PR] 744026385` |
| `com.google.android.gsf` | `16-13343139` |
| `com.google.android.partnersetup` | `100.740061114` |

Play 商店入口为 `com.android.vending/.AssetBrowserActivity`。商店能否登录、下载，还取决于网络、Google 账号与地区，不是 overlay 成功就等于商店可用。

音频侧再确认一次：

```sh
adb shell 'dumpsys media.audio_flinger | head -40'
```

应能看到 Output thread 与 HAL 写入；如果 `audioserver` 没有 AudioFlinger，回到 §4.2 检查 bind 是否成功。

## 7. 本机补充：Play 商店闪退的 `/data/app` 副本与 `MANAGE_USERS`

> 这一节是本机在 `PZ261A` 上补的失败面，不是上游方法的替代。上游方法把四个包挂成系统 priv-app；但如果之前用 `adb install` 或商店自更新留下过 `/data/app` 副本，PackageManager 仍可能选中那份第三方副本，Play 商店就会在启动时闪退，日志里常见 `SecurityException` / `MANAGE_USERS` 未授予。

### 7.1 先看 `pm path` 指向哪里

    pm path com.android.vending

- 输出 `package:/product/priv-app/Phonesky/Phonesky.apk`：overlay 的 priv-app 版本在生效。
- 输出 `package:/data/app/.../base.apk`：第三方副本在覆盖系统版本；`dumpsys package com.android.vending` 里的 `isUpdatedSystemApp=true` 是同一件事的旁证。

### 7.2 处置顺序（先保护音频，再动 zygote）

1. 先跑音频 bind：`sh scripts/audio_softreboot_fix.sh`。
2. 确认 overlay 在位：`mount | grep -E " on /product | on /system_ext "`。
3. 确认权限 XML：`grep -c MANAGE_USERS /product/etc/permissions/privapp-permissions-google-product.xml`。为 0 说明自备载荷的权限 XML 不完整；先换完整载荷，**不要用 `pm grant` 硬塞 privapp 权限**（`MANAGE_USERS` 是 signature|privileged 权限，普通 grant 不会改变系统扫描结果）。
4. 去掉 `/data/app` 副本。优先用只卸更新的命令（Android 10+ 支持；若命令不存在，再用下面的 `pm uninstall --user 0`）：

       pm uninstall-system-updates com.android.vending

   本机记录使用的是更粗暴的 `pm uninstall --user 0 com.android.vending`；它会清掉 user 0 的 Play 商店更新与数据，需要重新登录。两条都只影响当前用户，系统 priv-app 本体仍在。
5. 触发 PMS 重扫：优先 `setprop ctl.restart zygote`；本机在音频 bind 在位、`/data/app` 副本已卸后，也用 `kill -9 $(pidof zygote64)` 达到同样效果，但它更粗暴，只作为 fallback。
6. 等 1–2 分钟，按 §6 验证；额外看三项：

       pm path com.android.vending
       dumpsys package com.android.vending | grep -E "MANAGE_USERS|codePath=|isUpdatedSystemApp"
       logcat -d -b crash -t 300 | grep -c "Process: com.android.vending"

   通过标准：`pm path` 指回 `/product/priv-app/Phonesky/Phonesky.apk`；`MANAGE_USERS: granted=true`；crash 计数为 0；`ps -A | grep com.android.vending` 有进程。

### 7.3 这条补充的边界

- 只对**本人设备**、**自备载荷**、**临时 root** 有效；不改变 Google 账号、地区或 Play Integrity 的判定。
- `pm uninstall --user 0` 会清当前用户的商店数据；先确认不需要保留登录态。`pm uninstall-system-updates` 只卸更新，通常保留数据。
- 如果 `MANAGE_USERS` 在 XML 里本来就是 0，换 zygote 重启多少次都不会好；先修载荷/权限 XML。
- 本机记录来自 `PZ261A` / Android 16 / 临时 KernelSU；其它机型/增量不要照搬。

## 8. 回退与再次使用

- **回退**：冷重启即可。tmpfs、overlay、GMS 的系统应用身份全部消失；`/data` 里的 Play 商店数据通常保留，下次重新挂载后可继续使用。
- **不要**用 `umount /product` / `umount /system_ext` 强行卸载正在使用的系统分区视图；有进程占用时会失败，且可能让当前会话处于半挂载状态。需要撤销时直接冷重启。
- **再次使用**：每次冷启动后重新取得临时 root → 重新推送/挂载载荷 → 修音频 → 重启 zygote。root 不跨重启，这一步无法省略。

## 9. 已知限制与风险

- **仅当前开机有效**：不是持久化安装，不替代真正的系统级 GMS 集成。
- **不保证 Play 认证 / Play Integrity**：设备指纹、SELinux 状态、临时 root 与 overlay 都可能影响 Google 登录、Play Protect、银行类应用与部分游戏的反作弊判断。不要把本方案当作“过检测”。
- **账号与地区风险**：Google 可能要求二次验证、地区可用性或设备认证；账号受限与本方案无关，但可能被误判。
- **系统稳定性**：zygote 重启、音频 HAL、SystemUI 与厂商服务都可能受影响；务必先备份，按 [SAFE-SEQUENCE.md](SAFE-SEQUENCE.md) 的顺序操作。
- **第三方版权**：GMS 与 MindTheGapps 载荷的版权/许可由各自权利人决定；本仓库只记录方法，不提供载荷，不重新许可，也不对下载来源作担保。
- **仅限本人设备**：不得用于他人设备、单位配发设备、租赁设备或任何未授权设备。

## 10. 实机验证记录（脱敏）

- 设备：`PZ261A` / `pandora` / Android 16 / 内核 `6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k`。
- root：KernelSU LKM，`su -c id` 返回 `uid=0(root) context=u:r:ksu:s0`。
- GMS：上述四个包均注册为 `/product` 或 `/system_ext` 下的系统应用；Play 商店入口可解析。
- 会话性：冷重启后 `pm path com.google.android.gms` 不再指向 `/product`，符合预期。
- 未记录/未发布：设备序列号、账号、网络节点、完整 logcat 与任何 GMS 二进制。
