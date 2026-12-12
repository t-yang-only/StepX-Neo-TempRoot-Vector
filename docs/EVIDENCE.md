# 实机证据与复现（PZ261A · ab33）

> 结论先行：以下 4 张截图来自同一台 **StepX Neo（`PZ261A` / `pandora` / SM8845）**，截图时间 2026-12-12 09:31–09:32（日期取自文件接收时间）。它们证明：临时 root 以 **LKM** 方式工作、KernelSU 管理器为 **v3.3.1 (32680-5)**、Vector **2.2 (3080) · API 102** 已激活、NeoZygisk **v2.4 (289)** 已启用、HMA（隐藏应用列表）**3.8.3-520** 的系统服务在运行。
>
> 这些截图只证明「界面显示的状态」，**不证明任何具体检测产品的判定结果**；暴露面判据与自测口径见 [HIDING_暴露面收敛.md](HIDING_暴露面收敛.md)。
>
> 本库**不发布** `exp`、`kernelsu.ko`、管理器 APK、Vector / NeoZygisk / HMA 的模块包或 APK。复现所需的 root 获取与第三方组件需你自行从上游取得，并**只在你本人拥有并有权处置的设备**上操作。

## 1. 证据表

| # | 截图 | 证明了什么 | 截图中的关键读数 |
|---|---|---|---|
| 1 | [vector-activated.png](images/vector-activated.png) | Vector 框架在临时 root 下已激活 | `Vector 已激活`、`2.2（3080） · API 102` |
| 2 | [ksu-modules.png](images/ksu-modules.png) | KernelSU 模块列表里 Vector 与 NeoZygisk 均已启用 | `Vector v2.2 (3080-88f8e1fa-JingMatrix-Vector)`、`NeoZygisk v2.4 (289-08080ef-release)`，两个开关均为开 |
| 3 | [hma-activated.png](images/hma-activated.png) | 应用列表可见性模块（HMA）已激活 | `模块已激活 [3.8.3-520]`、`系统服务运行中 [104]` |
| 4 | [kernelsu-lkm.png](images/kernelsu-lkm.png) | 临时 root 以 LKM 方式工作，管理器版本与设备型号 | `工作中 [越狱模式]`、`版本: 32680-5 自定义`、`LKM`、`管理器版本 v3.3.1 (32680-5)`、`设备型号 StepX PZ261A`、`SELinux 状态 强制执行` |

截图 2 顶部有一张只露出部分说明的模块卡（名称在截图上方之外），仅凭可见文字无法确认是哪个模块，**不作为本库的证据**；本库只用 Vector 与 NeoZygisk 两张卡。

### 图片

![Vector 已激活：2.2（3080） · API 102](images/vector-activated.png)

![KernelSU 模块：Vector 2.2 与 NeoZygisk 2.4 均已启用](images/ksu-modules.png)

![HMA：模块已激活 3.8.3-520，系统服务运行中](images/hma-activated.png)

![KernelSU：LKM 越狱模式，管理器 v3.3.1（32680-5）](images/kernelsu-lkm.png)

## 2. 截图处理（隐私）

| 项 | 处理 |
|---|---|
| 元数据 | 原始 JPEG 用 Pillow 读取：`info` 为空、EXIF 条数 0；输出 PNG 只含 `IHDR/IDAT/IEND` 三种块，无 `tEXt/zTXt/iTXt/eXIf` |
| 状态栏 | 统一裁掉顶部 150 px：时间、通知图标、Wi-Fi/5G、电量、运营商均不可见 |
| 设备标识 | 无序列号、IMEI/MEID、MAC、Android ID、账号、手机号、通知内容 |
| KernelSU 截图 | 内核串与系统指纹由设备持有人打码；本库只保留机型 `PZ261A` |
| Vector 截图 | 只保留激活状态、版本号与公开统计；**裁掉第三方贡献者头像区**，不转载他人头像 |
| 最终尺寸 | 920×1898（3 张）、920×1035（Vector 截图） |

> 状态栏裁掉 150 px 后，截图顶部直接是应用内容。Vector 截图的底部裁在「77 次提交…」一行之后，避免出现半截文字。

## 3. 复现前置（硬条件）

| 项 | 本机实测值 | 说明 |
|---|---|---|
| 机型 | `PZ261A` / `pandora` / SM8845 | 同型号 |
| 系统 | Android 16 (SDK 36)，`BQ2A.260122.002-BP2A.250705.008 release-keys`，incremental **33** | 见 [README](../README.md) |
| 内核 | `6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k` | `profile.json` 的 `release` 与 `ko-syms.txt` 的 `# kernel_release` 是两道独立闸，二者都必须与 `uname -r` 完全一致 |
| KernelSU 管理器 | `v3.3.1 (32680-5)`，构建标记「自定义」，包名 `me.weishu.kernelsu` | 本库不发布管理器；签名与来源自行核对 |
| Vector | `v2.2 (3080-88f8e1fa-JingMatrix-Vector)` | 上游：<https://github.com/JingMatrix/Vector> |
| NeoZygisk | `v2.4 (289-08080ef-release)` | 上游：<https://github.com/JingMatrix/NeoZygisk>；`enable-vector.sh` 按模块目录 `/data/adb/modules/zygisksu` 取 monitor，若你的模块 id 不同请改脚本里的 `ZMOD` |
| HMA | `3.8.3-520` | 上游：<https://github.com/Dr-TSNG/Hide-My-Applist>；仅证明模块/系统服务在运行 |

**root 获取不在本库**：`exp` 与 `kernelsu.ko` 不随库分发。你需要自行从上游公开项目取得/构建（CVE-2026-99491 已公开，上游内核 6.12.117 已修复），并只在你本人拥有并有权处置的设备上使用；本库提供 `device/profile.json`（ab33）与 `device/ko-syms.txt`（261 符号）用于配对。

## 4. 复现步骤（命令级）

> 全程只对本人设备。任何一步失败，先回到「这次开机没有 root」的状态，不要叠加操作。

### 4.1 取得临时 root（只点火，不装模块）

按 [ROOT_临时root手册.md](ROOT_临时root手册.md) §2–§4 执行。推送 `exp`、`kernelsu.ko`、`profile.json`、`ko-syms.txt`、`prepko.sh`、`finish.sh`、`audio_softreboot_fix.sh` 到 `/data/local/tmp/oneroot/` 并把脚本转 LF 后，关键顺序是：

```sh
adb shell "echo me.weishu.kernelsu > /data/local/tmp/oneroot/mgr"
adb shell "sh /data/local/tmp/oneroot/prepko.sh"
adb shell "echo /data/local/tmp/oneroot/kernelsu.ko > /data/local/tmp/oneroot/ko.path"
adb shell "cat /data/local/tmp/oneroot/ko.path"
```

`prepko.sh` 生成 `ksud_mgr`、`kernelsu_mgr.ko`（404,928 B，**不与本库 261 符号表配对，只作回退**）与 `profile.me.weishu.kernelsu.json`；点火前必须把 `ko.path` 覆盖为 `kernelsu.ko`（500,656 B，与 261 符号表同源）。随后按 ROOT 手册 §3 原样执行点火命令（关键是 `CVE99491_SPRAY=skb` 与 `--profile profile.me.weishu.kernelsu.json`）。

判据：

```sh
su -c id
# 期望：uid=0(root) gid=0(root) context=u:r:ksu:s0
lsmod | grep kernelsu
```

收尾：

```sh
su -c 'sh /data/local/tmp/oneroot/finish.sh'
```

框架/用户态重启前先跑 `audio_softreboot_fix.sh`（见 [音频 HAL 修复](AUDIO_HAL_软重启修复.md)）。

### 4.2 安装模块

用 KernelSU 管理器安装（或 `ksud module install <zip>`）：

- Vector `v2.2 (3080)`
- NeoZygisk `v2.4 (289)`

两者都启用后，模块页应与截图 2 一致。**不要**在此时同时装来源不明的「一键隐藏」模块；它会覆盖 Zygisk 实现（见 [HIDING](HIDING_暴露面收敛.md) §5）。

### 4.3 拉起 Vector

```sh
adb push scripts/enable-vector.sh /data/local/tmp/
adb shell "su -c 'sh /data/local/tmp/enable-vector.sh'"
```

脚本顺序：`ksud sepolicy apply`（zygisksu → zygisk_vector）→ `chcon ... manager.apk` → 起 monitor → 杀旧 `vectord` 并起 `service.sh` → `kill -9 zygote64` → 等 25 秒。

判据（logcat）：

```text
VectorDaemon: Vector daemon started: lateInject=false, proxy=serial
VectorNative: Injected Vector framework into system_server.
```

管理器首页应为 `Vector 已激活` + `2.2 (3080) · API 102`（截图 1）。

### 4.4 HMA

安装 HMA 并在 Vector 的模块管理中启用；若启用后 HMA 仍显示未激活，再让 system_server 重新 fork（同 4.3 最后一步），以 HMA 首页显示为准。模块页应显示 `模块已激活 [3.8.3-520]`、`系统服务运行中 [104]`（截图 3）。HMA 的具体模板/应用清单不在本库，也不在截图内。

## 5. 判据汇总

| 层 | 命令/位置 | 期望 |
|---|---|---|
| root | `su -c id` | `uid=0(root) ... context=u:r:ksu:s0` |
| LKM | `lsmod` 输出含 `kernelsu` | 有 `kernelsu` |
| 管理器 | KernelSU 首页 | `工作中 [越狱模式]`、`LKM`、`v3.3.1 (32680-5)` |
| 模块 | KernelSU 模块页 | Vector 2.2 与 NeoZygisk 2.4 均为开 |
| Vector | Vector 首页 | `Vector 已激活`、`2.2 (3080) · API 102` |
| 框架注入 | logcat | `Injected Vector framework into system_server.` |
| HMA | HMA 首页 | `模块已激活 [3.8.3-520]`、`系统服务运行中 [104]` |
| SELinux | `getenforce` | `Enforcing` |

**健康三项**（SELinux 策略 / 系统框架注入 / Dex 优化器包装）的判据在 [VECTOR_LSPosed手册.md](VECTOR_LSPosed手册.md) §3；本轮截图只覆盖首页激活状态，不替代健康页的逐项核对。

## 6. 图片清单与哈希

| 文件 | 尺寸 | SHA-256 |
|---|---|---|
| `images/vector-activated.png` | 920×1035 | `1d5ddbecb2c2e3c697fcddedb0859650eb13689e5cd4d39f6e807ec07f542405` |
| `images/ksu-modules.png` | 920×1898 | `2763237ec743511404c5cf540d3c474de84d6cca6b7928366f1ce9df10a60b55` |
| `images/hma-activated.png` | 920×1898 | `2cd50f88b4cc15a9d894860d50a6f033cba7104f59d72d4305436bd94974b401` |
| `images/kernelsu-lkm.png` | 920×1898 | `881f45b1909442201d13bdc6913a81cf0051c20d055fa26fea8ed32375978b2e` |

校验：

```sh
# Linux / macOS
sha256sum docs/images/*.png

# Windows PowerShell
Get-ChildItem docs\images\*.png | Get-FileHash -Algorithm SHA256
```

## 7. 证据边界（不要外推）

- 只对 `PZ261A` + `6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k` + 上述版本组合验证；换固件/内核/模块版本需重新验证，其他版本可能直接不成立。
- 临时 root **不跨重启**；重启后需从 4.1 重来。Vector **不自启**；每次开机都要跑 4.3。
- 本机 **无 fastboot**；框架重启会拖死音频 HAL，需先打 [音频补丁](AUDIO_HAL_软重启修复.md)。
- 管理器「装着」与「隐藏管理器」存在结构性矛盾；截图 2/4 是「管理器装着」的状态，不代表更干净的暴露面。
- HMA 截图只证明模块与系统服务在运行，**不证明**任何具体检测产品的判定结果，也不构成规避承诺。
- 截图中的 GitHub 统计（stars/forks/issues/贡献者数）是拍摄时的页面快照，会随时间变化。

## 8. 失败分诊

| 现象 | 先查 |
|---|---|
| `oracle miss` / 0 命中 | 是否 `CVE99491_SPRAY=skb`；profile 的 `release` 与 `uname -r` 是否一致 |
| `RESULT=NEED_REBOOT` | 本次开机已点过火；重启，`--force-fire` 对 PARKED 无效 |
| Vector 显示未激活 | 先看 `manager.apk` 的 SELinux 标签，再看 sepolicy 是否在 daemon 启动前打（[VECTOR 手册](VECTOR_LSPosed手册.md) §2） |
| 注入失败、`libzygisk.so not found` | 先 `ksud sepolicy apply <模块>/sepolicy.rule`，再重启 daemon |
| 音频无声 | 框架重启后跑 `audio_softreboot_fix.sh` |
| 开机异常 | 安全模式删 `/data/adb/modules/<可疑模块>`；最后才是恢复出厂 |

---

**风险自担**：以上步骤只降低「没有回退点」的风险，不等于零风险。设备状态、固件、模块组合都会改变结果。
