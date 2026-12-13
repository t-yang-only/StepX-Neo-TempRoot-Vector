<div align="center">

# StepX Neo 临时 Root · Root 暴露面收敛 · Vector(LSPosed) 研究记录

**PZ261A / pandora / SM8845 · Android 16 · 内核 `6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k`**

![License](https://img.shields.io/badge/license-GPL--2.0-blue)
![Status](https://img.shields.io/badge/status-%E7%A0%94%E7%A9%B6%E8%AE%B0%E5%BD%95%C2%B7%E5%AE%9E%E6%9C%BA%E9%AA%8C%E8%AF%81-orange)
![Scope](https://img.shields.io/badge/scope-%E4%BB%85%E9%99%90%E6%9C%AC%E4%BA%BA%E6%8E%88%E6%9D%83%E8%AE%BE%E5%A4%87-red)

简体中文 · English（待补）

</div>

---

> [!WARNING]
> 本仓库仅面向**你本人拥有并有权处置的设备**上的安全研究与兼容性维护。
> 不提供代 root、远程协助、或针对任何第三方服务安全控制的绕过服务。
> 公开使用前请先读 [授权使用条款](docs/AUTHORIZED-USE.md) 与 [风险与法律规范确认](docs/RISK-AND-LEGAL.md)；
> 法律依据与「哪些条款不适用、为什么」的逐条说明见 [合规依据](docs/LEGAL-BASIS.md)。

## 先读：安全边界与风险自担

- **对象**：仅限你本人拥有并有权处置的设备。单位配发、租赁、借用、他人委托保管的设备，不在授权范围内。
- **范围**：只在 `PZ261A` + 内核 `6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k` 上实机验证。其它机型、其它增量版本不要照搬。
- **安全边界**：临时 root 不跨重启；Bootloader 锁死、**无 fastboot**；失败可能表现为不开机、卡开机、system_server 崩溃、音频 HAL 失效、模块冲突。可用的恢复手段只有系统内 adb、安全模式、恢复出厂。
- **风险自担**：所有操作由设备持有人自行执行并自行承担后果，包括但不限于数据丢失、设备不可用、保修失效、账号或第三方服务受限。作者不提供任何明示或默示担保，也不对按本文操作的结果负责。
- **推荐顺序**：先用最低风险方式取得临时 root（只点火、不装模块）→ 立即备份并校验 → 再装模块、NeoZygisk、Vector 与隐藏。完整步骤、判据与回退路径见 [安全操作顺序](docs/SAFE-SEQUENCE.md)。
- 本仓库不提供代操作、远程协助或收费服务。

## 这是什么

一条在**Bootloader 锁死、无 fastboot 通道**的量产机上成立的链路，前三段在内核/框架层，第四段是 GMS/Play 商店（附加），第五段是应用侧可用性；各段均有实机记录，合并稿的验证边界见对应文档：

| 段 | 做了什么 | 状态 | 关键限制 |
|---|---|---|---|
| 1. 临时 root | 用 CVE-2026-99491（wacom HID sibling `touch_input` UAF）取得内核任意写，late-load KernelSU LKM | ✅ 实机验证 | 不跨重启；每 boot 只有一次点火机会 |
| 2. 暴露面收敛 | `su_compat` 路径重定向、`selinux_hide`、mount namespace / DenyList、包名黑名单核对 | ✅ 实机验证 | 与「管理器必须装着」存在结构性矛盾 |
| 3. Vector(LSPosed) | Zygisk-Next/NeoZygisk 注入 + Vector daemon + 框架注入 system_server | ✅ 实机验证 | 临时 root 下不自启，每次开机需按固定顺序拉起 |
| 4. GMS/Play 商店（附加） | tmpfs + overlayfs 把自备 MindTheGapps 载荷合并到 `/product`、`/system_ext`，重启 zygote 触发 PMS 重扫；本机补充 `/data/app` 副本与 `MANAGE_USERS` 检查 | ✅ 实机验证（会话内；上游方法 + 本机补充） | 冷重启还原；不随库分发 GMS 载荷；需境外网络与音频 HAL 补丁 |
| 5. 应用侧可用性 | X / Google / 微信 的故障分层、代理残留清理、模块载入判据 | ✅ 实机验证（X/Google、微信）；框架通道 ✅ / 目标模块 ⚠️ 未证实 | 依赖当次开机的临时 root 与框架 |

本仓库是**独立研究记录**，不是参考仓库的 fork。方法、目录组织与设备适配思路参考了 [wsztdd-ui/StepX-Neo-CVE-2026-99491](https://github.com/wsztdd-ui/StepX-Neo-CVE-2026-99491) 与上游 [woshigenm/CVE-2026-99491-FANXIAOCHAO](https://github.com/woshigenm/CVE-2026-99491-FANXIAOCHAO)（均 GPL-2.0），差异见 [NOTICE.md](NOTICE.md)。

## 本机事实（adb / 设备节点读取，非文档推断）

| 项 | 值 |
|---|---|
| 机型 | `PZ261A` / `pandora` / SM8845 / Android 16 (SDK 36) |
| 系统 | `BQ2A.260122.002-BP2A.250705.008 release-keys`，incremental **33** |
| 内核 | `6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k`（clang 19.0.1 / kleaf） |
| Bootloader | `verifiedbootstate=green`、`flash.locked=1`、slot `_b` |
| fastboot | **不可用**：`adb reboot bootloader` 后 USB 完全不枚举（已实测，多头/多线/多主机复现） |
| 恢复通道 | 只有系统内 adb / 安全模式 / 恢复出厂；**没有** fastboot 兜底 |
| 临时 root 产物 | `su -c id` → `uid=0(root) context=u:r:ksu:s0`，KernelSU 模块 live |

## 实机证据

四张实机截图（状态栏已裁、元数据已清、未转载第三方头像）与逐项判据、复现前置、失败分诊见 [实机证据与复现](docs/EVIDENCE.md)。截图只证明界面状态，不针对任何具体检测产品；KernelSU 截图中的内核串与系统指纹已由持有人打码。

<p align="center">
  <img src="docs/images/vector-activated.png" width="300" alt="Vector 已激活 2.2 (3080) · API 102" />
  <img src="docs/images/kernelsu-lkm.png" width="300" alt="KernelSU LKM 越狱模式，管理器 v3.3.1 (32680-5)" />
</p>
<p align="center">
  <img src="docs/images/ksu-modules.png" width="300" alt="KernelSU 模块：Vector 2.2 与 NeoZygisk 2.4" />
  <img src="docs/images/hma-activated.png" width="300" alt="HMA 模块已激活 3.8.3-520" />
</p>

## 目录结构

```
README.md                 本文件
LICENSE                   GPL-2.0（与上游一致）
NOTICE.md                 第三方组件、许可与不随包分发项
SECURITY.md               漏洞披露与协作边界
docs/
  RISK-AND-LEGAL.md       ★ 风险与法律规范确认（发布前必读）
  LEGAL-BASIS.md          ★ 合规依据：哪些条款不适用、为什么（反向法条）
  AUTHORIZED-USE.md       授权使用条款（设备白名单与禁止用途）
  CONTENT-POLICY.md       内容分级与发布清单（A/B/C 三类）
  PUBLISH-CHECKLIST.md    公开前 go/no-go 检查表
  SAFE-SEQUENCE.md        ★ 安全操作顺序：先低风险 root → 立即备份 → 再动模块/框架
  EVIDENCE.md             ★ 实机证据、复现前置与判据（含 4 张脱敏截图）
  ROOT_临时root手册.md     从零/日常重打 root 的完整流程
  VECTOR_LSPosed手册.md    临时 root 下 Vector 的启动序列与两个「未激活」根因
  LSPOSED_管理器安装与激活验证.md  LSPosed 侧「框架在跑但管理器没装」的补齐与自证
  APPS_应用可用性故障史.md  ★ 应用侧三段故障（X/Google、微信、模块载入）与五级判据阶梯
  HIDING_暴露面收敛.md     隐藏 root 的机制说明与自测方法
  AUDIO_HAL_软重启修复.md   框架重启拖死音频 HAL 的根因与 bind 补丁
  GMS_临时系统化.md        GMS/Play 商店会话内 overlay 方法与 Play 商店闪退补充（用户自备载荷）
  images/                  实机截图（已裁状态栏、去元数据；哈希见 EVIDENCE.md）
device/
  profile.json            本机内核 profile（地址/偏移，不含厂商二进制）
  ko-syms.txt             KernelSU late-load 所需 261 符号表
scripts/
  enable-vector.sh        开机后拉起 monitor → sepolicy → daemon → zygote
  audio_softreboot_fix.sh 音频 HAL bind 补丁（会话内有效）
  gms_up.sh               挂载 GMS tmpfs + overlay（不下载/不分发载荷）
  gms_status.sh           只读核对四个包、商店入口、/data/app 副本与 MANAGE_USERS
  prepko.sh               从本机已装管理器提取 ksud 并生成 per-manager profile
environment/
  README.md               复现环境：版本、来源、安装顺序、校验（不含软件本体）
  manifest.json           机器可读的版本锁定与分发状态
  ARTIFACTS.md            精确载荷、哈希、来源与 ko 配对陷阱
  artifacts.sha256        5 个必需载荷的 SHA-256（载荷本身不入库）
  preflight.sh            只读预检：设备基线、管理器、载荷哈希、ko.path
```

## 已验证 / 未验证（不要混用）

**已验证**

- 临时 root 点火成功，`oracle hit` → `swap 1` → `ksu ready` 全链路；失败路径（`oracle miss`）也复现过。
- ab33 与参考库的 ab26 内核布局一致：260 个符号地址逐条相同，仅新增 `ksys_unshare`（模块 UND 需要）。
- Vector 2.2 (3080) 在临时 root 下激活；健康三项（SELinux 策略 / 系统框架注入 / Dex 优化器包装）全绿。
- LSPosed 侧（另一套模块）：框架已在运行（`lspctl status` 报 API 102 / System server connected），补装管理器后界面显示「已激活」，框架日志出现 `Loaded manager, skipping next steps`；安装前后音频基线不变。详见 [LSPosed 管理器安装与激活验证](docs/LSPOSED_管理器安装与激活验证.md)。
- 框架重启必然拖死 `audiohalservice.qti`；bind 补丁可规避（冷启动自动还原）。
- GMS/Play 商店：上游 TianSC7 的 tmpfs+overlay 方法（自备 MindTheGapps 16.0.0 arm64）在其 PZ261A 上实机验证；本机补充的 Play 商店闪退修复（`/data/app` 副本、`MANAGE_USERS`、zygote 重扫）见 [GMS 临时系统化](docs/GMS_临时系统化.md)。合并稿未重新跑整链。
- `su_compat=0` 后 `/system/bin/su` 从 app 视角消失；`selinux_hide` 减少 SELinux 状态类可见痕迹（自测口径与基线见 HIDING 文档，不针对任何具体检测产品）。
- 应用侧：X 的验证页死循环（WebView 内陈旧 `cf_clearance`）与系统代理残留在同轮内分别定位并清理，X/Google 恢复；微信「进不去钱包」实为账号被踢下线（进程落点 `LoginSmsUI`），本人重新登录后恢复。模块侧只到「框架通道通、目标模块未证实」。详见 [应用侧故障史](docs/APPS_应用可用性故障史.md)。

**未验证 / 结构性不可行**

- 持久化 root：BL 锁死 + 无 fastboot，**不可行**；任何「刷 boot/init_boot」的方案在本机都不成立。
- Vector 开机自启：临时 root 在 zygote 之后才存在，**注入窗口已关闭**；唯一入口是重启框架。
- 隐藏 root 与「管理器 UI 可用」同时成立：当前无解，只能二选一（见 HIDING 文档）。
- 其他固件版本（ab26 以外的增量）：profile 未逐版验证，换版本必须重跑 `adapt.py`。

## 不随库分发

`update.zip` / `boot.img` / `Image` / `vmlinux.elf` / `vmlinux.btf`（厂商版权）、管理器专有 `ksud`（由 `prepko.sh` 从你自己的管理器提取）、GMS/GApps 载荷（MindTheGapps 等，Google/第三方版权，用户自备）、设备序列号与运行日志。原因与自备方法见 [NOTICE.md](NOTICE.md)。

复现所需的软件版本、上游来源、安装顺序与校验方式见 [environment/README.md](environment/README.md)；精确载荷哈希与 ko 配对见 [environment/ARTIFACTS.md](environment/ARTIFACTS.md)；软件本体仍按 B/C 类政策不随库分发。

## 合规依据

> 本仓库记录的是作者**本人持有**的一台 StepX Neo（`PZ261A`）在其**本人设备**上的研究过程与配置方法，不适用于任何非本人所有的设备、受管设备、租赁设备或借用设备。
>
> 背景漏洞为 **CVE-2026-99491**（`HID: wacom: Fix Use-After-Free in wacom_intuos_pad`），由 **Linux**（kernel.org CNA）于 **2026-11-19** 公开发布，上游内核 **6.12.117** 已修复。本仓库发布的是该已公开漏洞在特定机型上的**适配记录**，不是首次披露，也不包含利用代码、复现步骤或可用工具。
>
> 本仓库**不分发**：利用源码或编译产物、KernelSU 内核模块、`ksud`、`manager.apk`，以及任何厂商固件（`update.zip` / `boot.img` / `init_boot` / `Image` / `vmlinux`）。
>
> 临时 root **不跨重启**，设备**无 fastboot 恢复通道**；文中「暴露面收敛」仅指对本机可见性状态的自测与记录，**不针对任何具体应用，不提供绕过其安全控制或付费/授权校验的方法**。
>
> 自有部分以 **GPL-2.0** 发布；所引用的上游项目各自保留原许可证，本仓库不分发其代码或二进制、不重新许可其作品。

逐条的法条要件比对（含「为什么这些条款不适用」）见 [docs/LEGAL-BASIS.md](docs/LEGAL-BASIS.md)。

## 许可

本仓库整理、适配脚本与文档以 **GPL-2.0** 发布（与上游一致）；第三方组件遵循其原始许可，见 [NOTICE.md](NOTICE.md)。

## 免责声明

本项目仅供**你本人拥有并授权的设备**上的安全研究与兼容性维护。CVE-2026-99491 已在上游修复（6.12.117），本记录只对 `6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k` 做过实机验证。不得用于未授权设备的入侵、破坏、规避安全控制或任何非法用途。因使用本资料造成的一切后果（含数据丢失、设备不可用、保修失效、账号或第三方服务受限）由使用者自行承担；作者不提供任何明示或默示担保，也不对按本文操作的结果负责。开始操作前请先读 [安全操作顺序](docs/SAFE-SEQUENCE.md)：先用最低风险方式取得临时 root，完成并校验备份，再改动模块与框架。
