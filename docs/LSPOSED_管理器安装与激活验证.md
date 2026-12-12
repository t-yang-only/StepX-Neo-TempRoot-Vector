# LSPosed 管理器：安装与激活验证（临时 root 下）

> 适用范围：**本人持有的** `PZ261A`（StepX Neo / Android 16）一台。
> 前置：已按 [临时 root 手册](ROOT_临时root手册.md) 取得临时 root；Zygisk 侧已装好并已注入 zygote（见 [Vector(LSPosed) 手册](VECTOR_LSPosed手册.md)）。
> 本文只记录「框架已在运行、但管理器没装」这一种状态怎么补齐并自证。**不提供取得 root 的手段，不分发任何管理器 APK。**

## 0. 一句话

模块目录里自带一份管理器 APK，**但它不会自己装到用户空间**。装之前 `lspctl status` 就能看到「System server: connected / 8 installed」——也就是**框架已经活着，只是没有人机界面**。补齐只要一条 `pm install`，装完不需要重启框架。

## 1. 状态判据：先分清「框架没起」和「管理器没装」

两个问题必须分开问，判据完全不同，混查会把「没界面」误报成「没注入」：

| 问题 | 只读判据 | 本机实测 |
|---|---|---|
| 框架在跑吗 | `<模块目录>/lspctl status` | `LSPosed 2.2.2 (7954)` / `API: 102` / `System server: connected` / `Modules: 8 installed, 6 enabled user states` |
| 管理器装了吗 | `pm list packages \| grep -i lsposed` | 安装前**无** `org.lsposed.manager`（只有 `org.matrix.vector.manager` 与一个 Xposed 模块） |

所以「管理器里显示未激活」这一句在本机是**不成立的**——管理器当时根本没装，谈不上显示什么。真正要修的是「没有界面」，不是「没注入」。

## 2. 模块目录里有什么（只读）

本机 `zygisk_lsposed` 模块目录下与本流程相关的文件：

```text
manager.apk        管理器本体（由模块自带，不入库、不分发）
daemon.apk         守护进程
framework.dex      框架入口
lspctl             命令行状态工具
lspd               守护进程可执行文件
sepolicy.rule      模块自带的 SELinux 策略
service.sh         模块自带启动脚本
```

`lspctl` 与 `lspd` 的存在说明「框架侧文件齐全」，**不等于**用户空间里有可启动的管理器。

## 3. 安装（一条命令，可逆）

在已取得临时 root 的会话里执行：

```sh
pm install -r <模块目录>/manager.apk
```

本机实测输出 `Success`，随后 `pm list packages` 里新增 `org.lsposed.manager`。

- **回退**：`pm uninstall org.lsposed.manager`（只删用户空间里的管理器，模块目录不动）。
- **不需要重启框架**，也**不需要动 Zygisk 注入链**——框架侧本来就是活的。
- 安装前后各跑一次音频基线（见 §5），确认这一步没有副作用。

## 4. 激活验证（按顺序，缺一不可）

| # | 判据 | 本机实测 |
|---|---|---|
| 1 | 管理器进程起得来 | `monkey -p org.lsposed.manager -c android.intent.category.LAUNCHER 1` |
| 2 | 三个相关进程都在 | `ps -A` 见 `zygiskd64-zygisk_lsposed`、`org.lsposed.manager`（普通应用 uid）、`lspd` |
| 3 | 界面读数 | `uiautomator dump` 读到 `API 102`、`已激活`、`2.2.2 (7954)`、`Dex 优化器包装器 支持 (已挂载)`、`Xposed API 调用保护 已启用` |
| 4 | 框架日志认账 | `<lspd 日志目录>/verbose_<时间戳>.log` 出现 `(org.lsposed.manager)[framework,Main,...] Loaded manager, skipping next steps` |

第 4 条是关键：**「管理器把自己登记为已加载、且后续步骤被跳过」是框架侧亲口承认**，比界面上的「已激活」四个字更有说服力。

判据边界（避免自欺）：

- **只看界面文字不够**：要同时看到 `ps -A` 里的管理器进程与框架日志里的加载行。
- **`logcat` 搜不到不代表没注入**：框架自己的日志写在模块的日志目录里，不在 logcat（见 [应用侧故障史](APPS_应用可用性故障史.md) §5.1）。
- **`/proc/<pid>/maps` 里没有注入库映射是正常的**：Zygisk 走 memfd 注入，本来就不会留下磁盘库路径映射。

## 5. 音频基线（必须前后一致）

本机任何框架侧操作都要带着音频基线走，因为「框架重启拖死音频 HAL」是已实测的结构性风险（见 [音频文档](AUDIO_HAL_软重启修复.md)）。本流程**不重启框架**，所以基线应当完全不变：

```sh
getprop vendor.audio.hal.stubmode          # 期望与操作前一致（本机：0）
grep -c vendor_audio_interfaces /proc/mounts   # 期望与操作前一致（本机：1）
```

实测安装前后两读数**完全相同**。若某次操作后 `stubmode` 变成 1 或 bind 计数变 0，说明踩进了音频降级路径，按音频文档处置。

## 6. 过程中的三个坑

### 6.1 `su -c` 只提权字符串里的第一条命令

把多条命令塞进一个 `su -c "a; b"` 里，**只有第一条被提权**，其余掉回原身份（表现为后续路径 `Permission denied` / `inaccessible or not found`）。可靠做法是**写成脚本文件再用 `su -c sh <路径>` 整体执行**。

### 6.2 设备上没有 `adb`

在设备 shell 里执行 `adb devices` 会报 `adb: inaccessible or not found`——`adb` 只存在于宿主机。设备内采集一律用系统自带命令（`pm` / `ps` / `getprop` / `dumpsys` / `uiautomator`）。

### 6.3 「装上管理器」会改变暴露面

管理器包名本身是可被枚举到的特征。装它换来的是**能看模块、能开关 scope、能读框架状态**；要更干净的暴露面就得卸掉它，二者不可兼得（见 [暴露面收敛](HIDING_暴露面收敛.md) §3）。取舍由设备持有人自己决定。

## 7. 与既有文档的关系

- [Vector(LSPosed) 手册](VECTOR_LSPosed手册.md)：Vector 侧的启动序列与「未激活」两个根因。本文是**另一套框架**（LSPosed）的「没界面」补齐，两者互不覆盖。
- [应用侧故障史](APPS_应用可用性故障史.md) §2：五级判据阶梯。本文属于第 2 级（框架在不在）与第 3 级（模块登记）的自证。
- [内容分级与发布清单](CONTENT-POLICY.md)：管理器 APK 属专有件，本库**不分发**，本文只给命令与判据。

## 8. 本流程的边界

- 只验证了「管理器装上 + 框架侧认账」，**没有**验证任何具体 Xposed 模块的功能是否正确。
- 只在 `PZ261A` + 指定内核串 + 本机当前这套模块版本上做过；换版本需重新核对 `lspctl status` 的版本与 API 行。
- 临时 root 不跨重启：重启后框架与模块状态需重新拉起，本文流程也要重做一遍。