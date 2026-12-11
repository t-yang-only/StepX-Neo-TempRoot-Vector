# 安全操作顺序：先低风险 root，再备份，最后才动模块与框架

> 结论先行：本机 **Bootloader 锁死、无 fastboot**。一旦模块或框架把系统拖到不能开机，能用的恢复手段只剩「系统内 adb（如果还起得来）」「安全模式」「恢复出厂」。所以第一次拿到临时 root 时**只点火、不装任何东西**；点火成功后第一件事是备份，校验通过后才动 KernelSU 模块、NeoZygisk、Vector 与隐藏。

## 0. 为什么必须是这个顺序

| 事实 | 后果 |
|---|---|
| 临时 root 不跨重启，每 boot 只有一次点火机会 | root 是「限时窗口」，备份必须在窗口内完成 |
| 无 fastboot：`adb reboot bootloader` 后 USB 完全不枚举 | 刷写类恢复不存在；改坏只能 adb / 安全模式 / 清数据 |
| 模块与框架改动可能 bootloop / system_server 崩溃 | 没有备份时，唯一出路常常是恢复出厂 |
| 框架重启必拖死 `audiohalservice.qti` | 每次实验都要额外验证音频 |
| 关 `su_compat` / 卸管理器会改变 `su` 可见性 | 备份与模块操作必须在隐藏**之前**做完 |

## 1. 五个阶段与准入门槛

| 阶段 | 做什么 | 进入条件 | 通过判据 | 失败处置 |
|---|---|---|---|---|
| 0 准备 | 只读采集设备事实、确认所有权、准备宿主机空间 | 能说出「失败后第一动作」 | 事实可复核（见 §2） | 停止，不试第二次 |
| 1 低风险点火 | 只 exp + late-load LKM，**不装模块、不启 Vector、不改隐藏开关** | 阶段 0 完成 | `su -c id` = `uid=0` / `u:r:ksu:s0`；`lsmod` 见 kernelsu | 读日志重试一次；再失败停止 |
| 2 立即备份 | 分区镜像 + `/data` 关键目录 + 属性与包清单 | 阶段 1 通过，**root 仍在** | §4 判据全绿 | 备份不成功 → 不进阶段 3 |
| 3 模块 / NeoZygisk | 一次装一个，每次重启验证 | 阶段 2 通过 | 能开机、su 可用、音频正常、注入计数正确 | 删模块目录 / `disable`，回到阶段 2 状态 |
| 4 Vector / 隐藏 | 按手册顺序拉起；隐藏与管理器 UI 二选一 | 阶段 3 连续两次重启稳定 | 健康三项全绿；暴露面自测符合基线 | 重启回无 root；按 `HIDING_暴露面收敛.md` 回退 |
| 5 收尾 | 记录时间点、备份位置、当前状态 | — | 下次开机可按文档复现 | — |

## 2. 阶段 0：准备（不写设备）

```bash
adb shell getprop ro.product.device             # pandora
adb shell getprop ro.build.version.incremental  # 33
adb shell uname -r
adb shell getprop ro.boot.slot_suffix           # _b
adb shell getprop ro.boot.flash.locked          # 1
adb shell getprop ro.boot.verifiedbootstate     # green
adb shell df -h /data
```

宿主机至少留出「关键目录备份 × 2」的空间。`/data` 用量大时不要做全量 tar 到同一分区。

## 3. 阶段 1：低风险点火（只拿 root）

明确**不做**的事：

- 不 `ksud module install` 任何模块
- 不装 NeoZygisk / Zygisk-Next，不启 Vector
- 不改 `su_compat` / `selinux_hide` / 包名黑名单
- 不卸载管理器（`ksud` 依赖它）

通过判据：

```bash
adb shell su -c id
# 期望：uid=0(root) gid=0(root) context=u:r:ksu:s0
adb shell su -c "lsmod | grep kernelsu"
adb shell su -c "ksud --version"
```

> 为什么这一步风险最低：LKM 只在内存里，重启即消失；不改分区、不写 `/system`、不常驻任何东西。失败最坏的结果是「这次没拿到 root」，重启再来。

## 4. 阶段 2：立即备份（root 还在的时候）

> 前置条件：`su` 仍可用。若已关闭 `su_compat` 或卸载过管理器，先按 `ROOT_临时root手册.md` 恢复到可执行 `su -c id` 的状态，再做备份。

### 4.1 分区镜像（只读，先确认名字）

```bash
adb shell su -c "ls -l /dev/block/by-name/ | grep -E 'boot|vbmeta|dtbo'"
adb shell su -c "dd if=/dev/block/by-name/init_boot_b   of=/data/local/tmp/init_boot_b.img   bs=1M"
adb shell su -c "dd if=/dev/block/by-name/boot_b        of=/data/local/tmp/boot_b.img        bs=1M"
adb shell su -c "dd if=/dev/block/by-name/vendor_boot_b of=/data/local/tmp/vendor_boot_b.img bs=1M"
adb shell su -c "dd if=/dev/block/by-name/vbmeta_b      of=/data/local/tmp/vbmeta_b.img      bs=1M"
adb pull /data/local/tmp/init_boot_b.img   backup/
adb pull /data/local/tmp/boot_b.img        backup/
adb pull /data/local/tmp/vendor_boot_b.img backup/
adb pull /data/local/tmp/vbmeta_b.img      backup/
```

镜像到手后**必须**与手上的同版本固件包比对 SHA-256（能对上才说明这份是干净的原厂镜像）：

```powershell
Get-FileHash -Algorithm SHA256 backup\init_boot_b.img
```

### 4.2 `/data` 关键目录

先看空间，再决定备份范围：

```bash
adb shell su -c "df -h /data"
```

最小集合（模块状态、账号库、系统设置都在里面）：

```bash
adb shell su -c "tar -czf /data/local/tmp/bk-adb.tgz    -C /data adb"
adb shell su -c "tar -czf /data/local/tmp/bk-system.tgz -C /data system"
adb shell su -c "tar -czf /data/local/tmp/bk-misc.tgz   -C /data misc"
adb pull /data/local/tmp/bk-adb.tgz    backup/
adb pull /data/local/tmp/bk-system.tgz backup/
adb pull /data/local/tmp/bk-misc.tgz   backup/
```

> 这些包内含模块状态、账号库与设备标识，**只放本地**，不要提交到公开仓库（见 `CONTENT-POLICY.md` §7）。

需要全量 `/data` 时，优先「流式落宿主机」，避免在 `/data` 内再写一份：

```bat
rem 在 cmd.exe 里执行；PowerShell 的 > 会做编码转换，不能用于二进制
adb exec-out su -c 'tar -c -C /data --exclude=data/local/tmp --exclude=data/media .' > backup\data-full.tar
```

### 4.3 属性与包清单（文本，体积小，价值高）

```bash
adb shell su -c "getprop"                 > backup/getprop.txt
adb shell su -c "getenforce"              > backup/getenforce.txt
adb shell su -c "cat /proc/cmdline"       > backup/cmdline.txt
adb shell su -c "mount"                   > backup/mount.txt
adb shell su -c "pm list packages -f"     > backup/packages.txt
adb shell su -c "ls -l /data/adb/modules" > backup/modules.txt
```

### 4.4 校验（不做这一步的备份不算备份）

```powershell
Get-ChildItem backup\*.img | Get-FileHash -Algorithm SHA256 | Format-Table
tar -tzf backup\bk-adb.tgz | Select-Object -First 20
```

判据：镜像大小与分区一致、tar 能列出目录、抽查文件 sha256 与设备上一致；把时间、固件版本、内核、每项 sha256 写进 `backup/MANIFEST.txt`。

恢复演练（只读，不写设备）：从备份里抽一个已知文件与设备上的同名文件比对。

```bash
tar -xzf backup/bk-adb.tgz -O adb/ksud | sha256sum          # 以实际存在的文件为准
adb shell su -c "sha256sum /data/adb/ksud"
```

收尾清理设备上的临时副本（备份已 pull 到宿主机之后）：

```bash
adb shell su -c "rm -f /data/local/tmp/*.img /data/local/tmp/bk-*.tgz"
```

## 5. 阶段 3–4：有备份之后才动模块与框架

顺序固定为：**KernelSU 模块 → 重启验证 → NeoZygisk（先 `ksud sepolicy apply`）→ 验证注入 → Vector → 隐藏**。

每装一个模块就重启一次，确认四件事：

1. 能正常开机到桌面
2. `su -c id` 仍可用
3. 音频正常（框架重启后必须单独验证）
4. 该模块自身的判据成立（如 `grep -c libzygisk /proc/$(pidof zygote64)/maps`）

失败处置优先级：

```bash
# 系统还能起
adb shell su -c "touch /data/adb/modules/<模块id>/disable"
adb shell su -c "rm -rf /data/adb/modules/<模块id>"
# 系统起不来 → 安全模式 / 恢复出厂（最后手段）
```

## 6. 明确不要做的事

- 第一次点火后直接装 Vector / 隐藏：没有可回退点，出事只能清数据
- 把唯一一份备份留在 `/data`：清数据、分区满、恢复出厂会一起没
- 把含序列号 / 账号 / IMEI / 运行日志的备份提交到公开库
- 在没确认原镜像可取回前刷任何分区（本机也无 fastboot，这条路本身不成立）
- 同时追求「隐藏生效」与「管理器 UI 可用」——当前无解，只能二选一

## 7. 回退路径

| 层 | 回退动作 | 需要 |
|---|---|---|
| 临时 root | 重启 | 无 |
| 模块 | 删目录 / 写 `disable` 文件 | root |
| 框架（Vector） | 重启后不再拉起 | 无 |
| 数据 | 用阶段 2 备份恢复，再 `restorecon` 修上下文 | root 或 recovery |
| 整机 | 恢复出厂 | 会清数据，**先确认备份已取出** |

## 8. 与其它文档的关系

- 设备事实与限制：`README.md`「本机事实」
- 从零 / 日常重打 root：`ROOT_临时root手册.md`
- 隐藏机制与自测：`HIDING_暴露面收敛.md`
- Vector 启动序列：`VECTOR_LSPosed手册.md`
- 音频 HAL：`AUDIO_HAL_软重启修复.md`
- 能公开什么：`CONTENT-POLICY.md` / `PUBLISH-CHECKLIST.md`
- 授权边界：`AUTHORIZED-USE.md`

---

**风险自担**：以上顺序降低的是「没有回退点」这一类风险，不等于零风险。设备状态、固件版本、模块组合都会改变结果；一切操作与后果由设备持有人自行承担。