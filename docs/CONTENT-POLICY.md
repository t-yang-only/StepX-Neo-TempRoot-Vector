# 内容分级与发布清单

本文把 [RISK-AND-LEGAL.md](RISK-AND-LEGAL.md) 的分级落成可执行清单：**每个文件进库前先归类，归类决定它能不能公开**。

## 1. 三类内容

| 类 | 定义 | 能否进公开库 | 处理方式 |
|---|---|---|---|
| **A** | 研究记录、原理、设备参数、自写脚本、哈希、失败复盘 | ✅ 可以 | 直接进库 |
| **B** | 武器化程度高或第三方权利复杂：预编译利用程序、内核模块、一键 APK、第三方模块包 | ⚠️ 受控 | Releases + SHA256 + 来源/许可说明；或只发源码 |
| **C** | 厂商版权物、专有二进制、个人信息、密钥 | ❌ 禁止 | 永不入库；历史里也不得有 |

## 2. 逐项归类表（本库实际文件）

| 路径 | 类 | 说明 |
|---|---|---|
| `README.md` / `docs/*.md` | A | 研究记录与操作手册 |
| `device/profile.json` | A | 内核地址/偏移，事实数据，不含厂商代码 |
| `device/ko-syms.txt` | A | 符号名 + 地址 |
| `scripts/enable-vector.sh` | A | 自写启动序列 |
| `scripts/audio_softreboot_fix.sh` | A | 自写 bind 补丁（不整份复制厂商 xml） |
| `scripts/prepko.sh` | A | 从用户本机管理器提取 ksud，本身不含专有件 |
| `binaries/exp` | B | GPL，武器化；Releases + SHA256 + 构建说明 |
| `binaries/kernelsu.ko` | B | GPL；同上 |
| `apk/*.apk` | B | 需附源码与签名说明，或只发源码 |
| 第三方模块 zip | B | 保留原许可与来源链接 |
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
