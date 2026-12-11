# 框架重启拖死音频 HAL：根因与 bind 补丁

> 现象：任何用户态/软重启（`stop;start`、`ctl.restart zygote`、KernelSU soft-reboot）之后，`audiohalservice.qti` 反复崩溃，system_server 卡在 AudioService，表现为开机卡死或无限重启。
> 状态：本机已复现、已定位、已用 bind 补丁规避（会话内有效）。

## 1. 根因

QTI 音频 HAL 在启动时读 `/vendor/etc/audio/vendor_audio_interfaces.xml`，其中 `agmservice` 与 `palservice` 两个 `<library>` 段标记为 `mandatory="true"`。热重启时 AGM 注册失败（`-114`），HAL 进入崩溃循环；由于是 mandatory，AudioService 一直等它，system_server 起不来。

冷启动时状态干净，不会触发；**只有热重启会**。这也是「临时 root 下重启框架」最危险的副作用。

## 2. 补丁（不写分区，bind 覆盖）

脚本：[`scripts/audio_softreboot_fix.sh`](../scripts/audio_softreboot_fix.sh)

```sh
VAI=/vendor/etc/audio/vendor_audio_interfaces.xml
P=/data/local/tmp/vai_patched.xml
setenforce 0
awk '/<library/ {name=$0} {ln=$0; if(name~/agmservice/||name~/palservice/) gsub(/mandatory="true"/,"mandatory=\"false\"",ln); print ln}' "$VAI" > "$P"
chcon u:object_r:vendor_configs_file:s0 "$P"
umount "$VAI" 2>/dev/null
mount --bind "$P" "$VAI"
setenforce 1
```

三个关键点：

1. **只改 `agmservice` / `palservice` 两段**，不要整份重写——其余段落的语义必须保持不变。
2. **`chcon` 不能省**：新文件默认是 `shell_data_file`，HAL 读不到；必须是 `vendor_configs_file`。
3. **`setenforce 0` 包住 mount**：bind mount 到 `/vendor` 需要 permissive 窗口；完成后立刻 `setenforce 1`。

## 3. 验证

```sh
pidof audioserver                       # 非空
ps -A | grep audiohalservice            # 有进程
grep vendor_audio_interfaces /proc/mounts   # 有 bind
grep -c 'mandatory="true"'  /vendor/etc/audio/vendor_audio_interfaces.xml   # 5
grep -c 'mandatory="false"' /vendor/etc/audio/vendor_audio_interfaces.xml   # 6
```

## 4. 局限

- **会话内有效**：冷启动后 bind 消失，文件回到原始状态（这也是安全的：冷启动本来就不需要补丁）。
- **音频功能降级**：`mandatory=false` 意味着 AGM/PAL 注册失败不再阻塞开机，音频可能不可用。这是「能开机」与「有声音」之间的取舍。
- 补丁只解决「热重启卡死」，不解决「Vector 需要重启框架」这个前提。

## 5. 不要做的事

- 不要 `setprop ctl.restart zygote`：本机实测它等于整机重启（adb 掉线、boot_id 变化、KernelSU 模块消失）。
- 不要在没有补丁的情况下 `stop;start` 或 soft-reboot。
- 不要永久修改 `/vendor`（需要 remount，且会被 verity 拒绝）。
