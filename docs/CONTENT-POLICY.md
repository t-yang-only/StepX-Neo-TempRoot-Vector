# 内容分级与发布清单

本文把 [RISK-AND-LEGAL.md](RISK-AND-LEGAL.md) 的分级落成可执行清单：**每个文件进库前先归类，归类决定它能不能公开**。

## 1. 三类内容

| 类 | 定义 | 能否进公开库 | 处理方式 |
|---|---|---|---|
| **A** | 研究记录、原理、设备参数、自写脚本、哈希、失败复盘 | ✅ 可以 | 直接进库 |
| **B** | 武器化程度高或第三方权利复杂：预编译利用程序、内核模块、一键 APK、第三方模块包 | ❌ 不进公开库（仅私有留档） | 本库不发布；如未来确需分发，须另附 SHA256 + 来源/许可说明并单独做法务评估 |
| **C** | 厂商版权物、专有二进制、个人信息、密钥 | ❌ 禁止 | 永不入库；历史里也不得有 |

## 2. 逐项归类表（本库实际文件）

| 路径 | 类 | 说明 |
|---|---|---|
| `README.md` / `docs/*.md` | A | 研究记录与操作手册 |
| `docs/GMS_临时系统化.md` | A | 方法记录，不含 GMS 载荷 |
| `docs/images/*.png` | A | 实机截图：已裁状态栏、去元数据、无设备标识；Vector 截图未转载第三方头像 |
| `device/profile.json` | A | 内核地址/偏移，事实数据，不含厂商代码 |
| `device/ko-syms.txt` | A | 符号名 + 地址 |
| `scripts/enable-vector.sh` | A | 自写启动序列 |
| `scripts/audio_softreboot_fix.sh` | A | 自写 bind 补丁（不整份复制厂商 xml） |
| `scripts/gms_up.sh` | A | 自写挂载脚本，不下载/不分发载荷 |
| `scripts/gms_status.sh` | A | 只读状态探针（含 /data/app 副本与 MANAGE_USERS 检查） |
| `scripts/prepko.sh` | A | 从用户本机管理器提取 ksud，本身不含专有件 |
| `binaries/exp`（本库未收录） | B | GPL，武器化；本库不发布 |
| `binaries/kernelsu.ko`（本库未收录） | B | GPL；本库不发布 |
| `apk/*.apk`（本库未收录） | B | 本库不发布；仅源码留档 |
| 第三方模块 zip（本库未收录） | B | 本库不发布；如在他处转载须保留原许可与来源链接 |
| GMS/GApps 载荷（MindTheGapps 等，本库未收录） | C | Google/第三方版权；用户自备，不随库分发 |
| `update.zip` / `boot.img` / `Image` / `vmlinux.*` | C | 厂商版权 |
| `ksud` / `manager.apk` / 混淆库 | C | 专有 |
| 设备日志 / 截图含序列号 | C | 个人信息 |
| `*.key` / `*.jks` / `.env` | C | 密钥 |

## 3. 发布前隐私扫描（R-08 的执行版）

> 注：本文件自身包含上述模式串（作为搜索示例），扫描时会自命中，属预期。判断是否干净时，以「排除 `docs/CONTENT-POLICY.md` 后的结果」为准。

在仓库根执行，**任何命中都要人工确认后处理**：

```bash
# 1) 设备标识与账号
grep -rInE "([0-9A-Fa-f]{8,}\s*$)|ZYPZ|serialno|ro\.serialno|android_id|IMEI|imsi" . \
  --exclude-dir=.git --exclude-dir=node_modules

# 2) 本机绝对路径 / 用户名
grep -rInE "([A-Za-z]:\\\\Users\\\\|/home/[a-z]|/Users/[A-Za-z])" . --exclude-dir=.git

# 3) 内网地址与代理
grep -rInE "(10\.[0-9]+\.[0-9]+\.[0-9]+|192\.168\.[0-9]+\.[0-9]+|127\.0\.0\.1:[0-9]+)" . --exclude-dir=.git

# 4) 密钥与令牌
grep -rInE "(BEGIN [A-Z ]*PRIVATE KEY|ghp_[A-Za-z0-9]{20,}|sk-[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16})" . --exclude-dir=.git

# 5) 大文件（固件/镜像/压缩包）
find . -type f -size +50M -not -path "./.git/*" -exec ls -lh {} \;
```

PowerShell 等价：

```powershell
Get-ChildItem -Recurse -File | Where-Object { $_.FullName -notmatch "\\\.git\\" -and $_.Length -gt 50MB } |
  Select-Object Length, FullName
Select-String -Path (Get-ChildItem -Recurse -File -Include *.md,*.sh,*.ps1,*.json,*.txt).FullName -Pattern "ZYPZ|serialno|BEGIN .*PRIVATE KEY|ghp_"
```

## 4. 历史清理（删文件不等于删历史）

C 类文件一旦进过提交，必须重写历史或重建仓库：

```bash
# 找出历史里出现过的大文件/敏感文件
git log --all --oneline --name-only | sort -u | grep -iE "boot\.img|Image|vmlinux|update\.zip|ksud|manager\.apk|\.key$"

# 选项一：git filter-repo 重写（推荐，需另装）
git filter-repo --invert-paths --path <file> --force

# 选项二：干净首发布（最彻底）
# 新建空仓库 → 只提交当前干净树 → 首次 push
```

> 公开仓库的拦截点必须在**自己 push 之前**。PR 审核不是防线：分支一 push、PR 一开就全球可见。

## 5. 二进制发布的最小要求（R-07）

每个 B 类文件必须同时具备：

1. **SHA256**（写进 `SHA256SUMS`，随 Release 附带）；
2. **构建说明**：从哪个仓库、哪个 commit、什么工具链、什么参数构建；
3. **源码位置**：GPL 组件的完整对应源码（可指向 upstream 的固定 commit）。

缺任何一项，不发布该二进制。

## 6. 表述规范（降低定性风险）

| 不写 | 改写为 |
|---|---|
| 一键 root 任意 StepX Neo | 仅对 `PZ261A` + 指定内核串验证的临时 root 流程 |
| 免检测 / 过检测 | 减少不必要的暴露面 / 自测暴露面 |
| 通用隐藏方案 | 本机在特定模块组合下的暴露面记录 |
| 支持所有版本 | 仅验证 ab33；其他版本需自行重跑 `adapt.py` |
| 永久 root | 临时 root（不跨重启） |

## 7. 字库、图片与上游子库（补充规则）

### 7.1 字库 / 字体文件：一律不入库

`*.ttf` `*.otf` `*.ttc` `*.woff` `*.woff2` `*.eot` 已在 `.gitignore` 中屏蔽。

理由不是「体积」，而是授权链：厂商字体常带子集化限制、嵌入限制与再分发禁令，而这些限制往往藏在 EULA 而非文件头里。仓库要展示字形时，只写系统字体名或用系统默认字体截图，不携带字体二进制。

### 7.2 图片 / 截图：先脱敏，再入库

截图是本库最容易夹带设备特征的地方。入库前逐张检查：

| 检查项 | 具体位置 | 处置 |
|---|---|---|
| EXIF / 元数据 | GPS、设备型号、序列号、拍摄软件、时间戳 | 重编码为 PNG（如 `magick in.jpg -strip out.png`）后再入库 |
| 状态栏 | 运营商、Wi-Fi SSID、电量旁的设备名、通知内容 | 裁掉状态栏或打码 |
| 应用内文本 | 账号名、会话标题、手机号、订单号 | 打码或换测试数据重截 |
| 文件管理器 | 绝对路径、用户名、挂载点 | 只截应用内界面，不截带路径的列表 |
| 终端 | `adb devices` 输出（含序列号）、`getprop` 输出 | 用占位符替换后重截 |

> 本库当前 4 张截图的实际处理：顶部 150 px 状态栏整体裁除；原始 JPEG 无 EXIF，输出 PNG 仅含 `IHDR/IDAT/IEND`；KernelSU 截图的内核串/系统指纹由持有人打码；Vector 截图只保留激活状态与版本号，未转载第三方贡献者头像。清单与 SHA-256 见 [EVIDENCE.md](EVIDENCE.md)。

### 7.3 上游子库 / vendored 依赖：不整仓复制

不在本库内放 `upstream/`、`vendor/`、`third_party/` 这类整仓副本。引用他人项目时只写三样：**仓库地址 + 固定 commit + 许可类型**。

这一条与参考库的差异是刻意的：把上游利用源码、编译产物、符号表整份搬进来，会让本库从「设备适配记录」变成「利用工具分发点」，同时把上游的许可义务与出口管制风险一并继承过来。本库只保留自己实测得到的数据与自写脚本。

### 7.4 设备特征：能定位到单台机器的都不发

以下字段属于「设备特征」，不进公开库：

- 序列号、IMEI / MEID、MAC、Android ID、广告 ID、GSF ID；
- `ro.boot.serialno`、`ro.serialno`、USB 序列号、ADB 公钥指纹；
- Wi-Fi SSID / BSSID、运营商名、GPS 坐标、精确时区 + 语言组合；
- 完整 `getprop` / `dumpsys` 输出、带时间戳的 `logcat`；
- 构建指纹中能唯一定位到本机的那一段（`ro.build.fingerprint` 整串建议只保留机型与内核串）。

**保留**机型代号（PZ261A）、芯片（SM8845）、内核 release 串、分区哈希——这些是同型号共有的，换一台设备即相同或换版本即失效，不构成个人信息。
