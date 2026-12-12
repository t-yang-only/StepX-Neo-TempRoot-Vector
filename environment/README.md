# 复现环境（Reproduction Environment）

> 本目录锁定“复现需要什么、从哪里取得、按什么顺序装、怎么判断成功”，**不承载软件本体**。
> 与 [CONTENT-POLICY](../docs/CONTENT-POLICY.md) 的关系：A 类清单可公开；B 类二进制（`exp`、`kernelsu.ko`、管理器 APK、第三方模块包）不随库分发；C 类厂商固件/专有件永不入库。

## 0. 一句话结论

复现这个仓库需要三样东西：**同型号设备 + 同内核串 + 同版本组件**。前两项由设备和固件决定；第三项按下面的清单从上游取得，或从你自己的设备提取。仓库提供版本锁定、配对判据、安装顺序和校验方法，不是软件下载站。

## 1. 环境基线（必须逐项一致）

| 项 | 本机验证值 | 不一致时 |
|---|---|---|
| 机型 | `PZ261A` / `pandora` / SM8845 | 不要照搬本库的偏移与符号 |
| Android | 16（SDK 36） | 换大版本需重新验证 |
| 构建 | `BQ2A.260122.002-BP2A.250705.008 release-keys` | 只对同增量版本负责 |
| incremental | **33** | 换增量版本需重跑 `adapt.py` 并重新配对 `profile.json` / `ko-syms.txt` |
| 内核 | `6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k` | `profile.json` 的 `release` 与 `ko-syms.txt` 的 `# kernel_release` 是两道独立闸，任一不一致都会被预检拒绝 |
| Bootloader | `flash.locked=1`、`verifiedbootstate=green`、slot `_b` | 本机无 fastboot 通道 |
| root 形态 | CVE-2026-99491 late-load KernelSU LKM | 不跨重启；每次开机只有一次点火机会 |

> 基线的来源是设备上的 `getprop` / `uname -r` / `adb` 实测，不是文档推断。换设备、换固件、换内核后，本库的 `device/profile.json` 与 `device/ko-syms.txt` 不能直接沿用。

## 2. 软件清单（版本锁定）

| 组件 | 本机验证版本 | 包名 / 模块 id | 上游 / 来源 | 许可 | 本库分发 |
|---|---|---|---|---|---|
| KernelSU 管理器 | `v3.3.1 (32680-5)`，构建标记“自定义” | `me.weishu.kernelsu` | <https://github.com/tiann/KernelSU> | 见管理器声明 | 否 |
| KernelSU LKM | 与上述管理器同源 | `kernelsu` | 由管理器/上游构建 | GPL-2.0 | 否 |
| CVE-2026-99491 `exp` | 与 ab33 配对的构建 | 无 | 公开 CVE 的上游项目 | 见上游 | 否 |
| Vector | `v2.2 (3080-88f8e1fa-JingMatrix-Vector)` | 模块目录 `zygisk_vector`（以你的安装为准） | <https://github.com/JingMatrix/Vector> | 见上游 | 否 |
| NeoZygisk | `v2.4 (289-08080ef-release)` | `zygisksu` | <https://github.com/JingMatrix/NeoZygisk> | 见上游 | 否 |
| HMA（可选） | `3.8.3-520` | 以安装包为准 | <https://github.com/Dr-TSNG/Hide-My-Applist> | 见上游 | 否 |
| 设备 profile | ab33 | `device/profile.json` | 本库（A 类） | GPL-2.0 | **是** |
| 符号表 | 261 symbols | `device/ko-syms.txt` | 本库（A 类） | GPL-2.0 | **是** |
| 启动/收尾脚本 | 本库版本 | `scripts/*.sh` | 本库（A 类） | GPL-2.0 | **是** |
| 厂商固件 | `1.1.0.0`（incremental 33，2026-12-08） | 不适用 | 设备/官方渠道 | 厂商版权 | 否（C 类） |

HMA 是可选的自测组件，不是 root 或 Vector 的必要条件；**具体模板/应用清单不在本库**，本库只到机制与自测级，不承诺具体隐藏效果。第三方“一键 root / 一键隐藏”壳不在本复现路径内，不要用它们替代上面的组件。

## 3. 获取与配对

### 3.1 管理器、ksud 与 ko 的配对

`prepko.sh` 会从**当前已安装的管理器**里抽取 `ksud` 与 `kernelsu_mgr.ko`，并生成 `profile.<manager>.json`。它仍要跑，因为 `ksud` 与 profile 由这一步提供；但 `kernelsu_mgr.ko`（404,928 B）**不是**本库 261 符号表对应的模块。

工作路径固定为：

```text
exp (d1109c72…) + kernelsu.ko (67c5d9e9…) + device/ko-syms.txt (f1b070fb…)
```

`kernelsu_mgr.ko` 与 `device/ko-syms.txt` 混配会在 `exp` 预检处报 `ko-syms precheck failed rc=2`。

```sh
# 1) 管理器包名必须与 exp 的 --ksu-manager 一致
adb shell "echo me.weishu.kernelsu > /data/local/tmp/oneroot/mgr"

# 2) 推送随包 ko（不是 prepko 产物）
adb push artifacts/kernelsu.ko /data/local/tmp/oneroot/kernelsu.ko

# 3) 抽 ksud/profile（准备阶段）
adb shell "sh /data/local/tmp/oneroot/prepko.sh"

# 4) 关键：prepko 默认把 ko.path 指向 kernelsu_mgr.ko，覆盖为随包 ko
adb shell "echo /data/local/tmp/oneroot/kernelsu.ko > /data/local/tmp/oneroot/ko.path"
adb shell "cat /data/local/tmp/oneroot/ko.path"
# 期望：/data/local/tmp/oneroot/kernelsu.ko
```

产物：`ksud_mgr`、`kernelsu_mgr.ko`、`profile.me.weishu.kernelsu.json`。`ksud` 与 profile 用于点火；`kernelsu_mgr.ko` 只作回退，不作为主路径。

### 3.2 `exp`

- 只使用与你当前内核串配对的构建；换内核后旧 `exp` 的偏移不成立。
- 只在你本人拥有并有权处置的设备上运行；本库不提供利用源码或编译产物。
- 取得后先记录 `sha256`、文件大小和来源，再执行；不要用来路不明的“一键包”替代。

### 3.3 Vector / NeoZygisk / HMA

- 从上游 release 取得与表中版本一致的包；安装前读 `module.prop` 的 `version` / `versionCode`。
- NeoZygisk 的模块目录默认是 `zygisksu`；如果你的模块 id 不同，改 `scripts/enable-vector.sh` 里的 `ZMOD`。
- Vector 的 sepolicy 目录默认是 `zygisk_vector`；首次启用前先应用 `sepolicy.rule`，否则会出现 `libzygisk.so not found` 的假故障。
- HMA 装好后在 Vector 的模块管理里启用；若首页仍显示未激活，再让 `system_server` 重新 fork（见 [VECTOR 手册](../docs/VECTOR_LSPosed手册.md) §2）。

### 3.4 精确载荷与预检

- [`ARTIFACTS.md`](ARTIFACTS.md) 记录 5 个必需文件的来源与 SHA-256；[`artifacts.sha256`](artifacts.sha256) 可直接 `sha256sum -c`。
- [`preflight.sh`](preflight.sh) 只读检查设备基线、管理器 APK、`device/profile.json`、`ko-syms.txt`、`exp`、`kernelsu.ko` 和 `ko.path`；不执行 `exp`、不写设备。
- 载荷放在 `artifacts/`（已被 `.gitignore` 整目录忽略），不要提交：

```text
artifacts/
  exp
  kernelsu.ko
  managers/KernelSU_v3.3.1_32680-release.apk
  modules/Vector-v2.2-3080-Release.zip
  modules/NeoZygisk-v2.4-289-release.zip
```

```sh
sha256sum -c environment/artifacts.sha256
ARTIFACTS_DIR="$PWD/artifacts" sh environment/preflight.sh --local-only --full
ARTIFACTS_DIR="$PWD/artifacts" sh environment/preflight.sh --full --check-ko-path
```

## 4. 安装顺序（每次开机）

> 完整命令、点火参数和失败分诊在 [ROOT 手册](../docs/ROOT_临时root手册.md) 与 [SAFE-SEQUENCE](../docs/SAFE-SEQUENCE.md)。本节只给顺序，避免把参数抄错。

1. 正常开机，等系统完全起来；锁屏静置 2–3 分钟，不要碰屏幕。
2. 推送本轮所需文件：`exp`、`artifacts/kernelsu.ko`、`device/profile.json`、`device/ko-syms.txt`、`scripts/prepko.sh`、`scripts/finish.sh`、`scripts/audio_softreboot_fix.sh`。
3. 写 `mgr` 文件 → 跑 `prepko.sh` → **把 `ko.path` 覆盖为 `/data/local/tmp/oneroot/kernelsu.ko`** → 按 ROOT 手册 §3 点火（关键参数是 `CVE99491_SPRAY=skb` 与 `--profile profile.<manager>.json`）。
4. 判据：`su -c id` 返回 `uid=0(root)` 且 `context=u:r:ksu:s0`；`lsmod` 含 `kernelsu`。
5. 跑 `finish.sh`；如果接下来要重启框架/用户态，先跑 `audio_softreboot_fix.sh`。
6. 安装并启用 NeoZygisk，再安装并启用 Vector；跑 `scripts/enable-vector.sh`；按 [VECTOR 手册](../docs/VECTOR_LSPosed手册.md) §3 核对健康三项。
7. 可选：安装 HMA 并在 Vector 中启用；以 HMA 首页的“模块已激活 / 系统服务运行中”为准。

**不要**在一次开机里叠加多个隐藏模块、Zygisk 实现或来源不明的“一键修复”。它们会互相覆盖，且失败后很难判断是哪一层的问题。

> `prepko.sh` 默认把 `ko.path` 指向 `kernelsu_mgr.ko`（404,928 B），与 `ko-syms.txt` 不配对；不覆盖会报 `ko-syms precheck failed rc=2`。

## 5. 复现等级

| 等级 | 你需要什么 | 能保证什么 | 不能保证什么 |
|---|---|---|---|
| L1 文档级 | 本库文档 + 同型号设备 | 能核对基线、版本、判据和失败分诊 | 不能证明你的设备能点火 |
| L2 组件级 | 自己的临时 root + 表中同版本组件 + 载荷哈希匹配 | 能复现模块启用与 Vector 注入的主路径；隐藏只到机制/自测 | 不保证具体隐藏效果；管理器/ko/exp 的具体构建可能不同，偏移与行为可能有差异 |
| L3 逐字节级 | 与本机完全相同的 `exp`（`d1109c72…`）/ `kernelsu.ko`（`67c5d9e9…`）/ 管理器（`b4a059ac…`） | 才谈得上“同一套样本”的复现 | 本库不分发这些文件，也不对来源不明的副本背书 |

本库的默认可验证范围是 **L1 + L2**。L3 需要你自己持有同一批二进制并逐项比对哈希；没有哈希与来源记录，不要声称 L3。

## 6. 不随库分发

| 内容 | 原因 | 如何自备 |
|---|---|---|
| `exp`（CVE-2026-99491 利用程序） | B 类；武器化程度高 | 从公开 CVE 的上游项目取得/构建；仅本人设备 |
| `kernelsu.ko` / `kernelsu_mgr.ko` | B 类；内核模块 | 主路径用 `kernelsu.ko`（500,656 B，与 261 符号表同源）；`kernelsu_mgr.ko` 仅作回退 |
| 管理器 APK、`ksud` | B/C 类；专有或来源复杂 | 从管理器官方渠道取得；`prepko.sh` 运行时提取 |
| Vector / NeoZygisk / HMA 的模块包或 APK | B 类；第三方权利 | 从各自上游 release 取得，保留原许可与来源 |
| 厂商固件 `update.zip` / `boot.img` / `init_boot` / `Image` / `vmlinux` | C 类；厂商版权 | 从本人设备或官方渠道取得 |
| 设备日志、未脱敏截图、序列号 | C 类；个人信息 | 不公开；自测时本地保存 |
| 密钥、签名、账号 | C 类 | 永不入库 |

## 7. 校验命令

```sh
# 0) 必需载荷（artifacts/ 已按 3.4 放置）
sha256sum -c environment/artifacts.sha256
ARTIFACTS_DIR="$PWD/artifacts" sh environment/preflight.sh --local-only --full

# 1) 本库自带的配对输入
sha256sum device/profile.json device/ko-syms.txt
# 期望：
#   a53647563d35d361f20c0dc020e9acbedb67b31d8be42967c555fb9456ae40e2  device/profile.json
#   f1b070fb008657b51fd46fd6b81fb909ab103a6e36a0ddac629073746f2d00cb  device/ko-syms.txt

# 2) 设备基线
adb shell getprop ro.build.version.incremental
adb shell getprop ro.build.version.security_patch
adb shell uname -r

# 3) 管理器签名与版本
apksigner verify --print-certs <manager.apk>

# 4) 模块版本（把 <module.zip> 换成实际文件）
unzip -p <module.zip> module.prop

# 5) 运行时判据
adb shell "su -c id"
adb shell "su -c lsmod | grep kernelsu"
adb shell getenforce
```

本目录的文档哈希见 [`CHECKSUMS.sha256`](CHECKSUMS.sha256)。

## 8. 边界

- 只对 `PZ261A` + `6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k` + 表中版本组合验证；其他固件/内核/模块版本需重新验证。
- 临时 root 不跨重启；Vector 不自启；框架重启会拖死音频 HAL，先打音频补丁。
- 本机无 fastboot；恢复手段只有系统内 adb、安全模式、恢复出厂。
- 本目录是复现说明，不是软件分发点，也不构成对任何第三方检测产品的规避承诺。
- HMA 的具体模板/应用清单不在本库；本库只到机制与自测级，不承诺具体隐藏效果。

## 9. 变更记录

| 日期 | 变更 |
|---|---|
| 2026-12-12 | 初版：锁定 ab33 基线与 KernelSU v3.3.1 / Vector 2.2 / NeoZygisk 2.4 / HMA 3.8.3-520；明确 B/C 类不随库分发。 |
| 2026-12-12 | 增加 `ARTIFACTS.md` / `artifacts.sha256` / `preflight.sh`；修正 `kernelsu.ko` 500,656 与 `ko-syms.txt` 的配对，`kernelsu_mgr.ko` 仅作回退；HMA 明确为机制级。 |
