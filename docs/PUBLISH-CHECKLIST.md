# 公开前 go/no-go 检查表

> 用法：逐项执行并记录结果。任何一项为「否」，**不公开**。
> 原则：公开仓库的拦截点必须在**自己 push 之前**；PR 审核不是防线。

## A. 内容

- [ ] A1 `git ls-files` 里没有 `update.zip` / `boot.img` / `Image` / `vmlinux.*` / `*.apk` 以外的专有件。
- [ ] A2 没有 `ksud` / `manager.apk` / 混淆库。
- [ ] A3 没有 `.env` / `*.key` / `*.jks` / `keystore`。
- [ ] A4 没有设备序列号、IMEI、账号、真实用户路径、内网 IP。
- [ ] A5 没有厂商闭源配置文件的完整副本（只允许关键行引用）。
- [ ] A6 隐藏章节只到「机制 + 自测」，没有针对具体 App 的分步配方。
- [ ] A7 没有字体文件（`*.ttf/*.otf/*.ttc/*.woff*`）；图片已去 EXIF、已裁/遮状态栏与账号信息。
- [ ] A8 没有 `upstream/`、`vendor/` 这类整仓副本；引用他人项目只写「仓库 + commit + 许可」。

## B. 历史

- [ ] B1 `git log --all --name-only` 里没有出现过 C 类文件。
- [ ] B2 若出现过：已用 `git filter-repo` 重写，或改为干净首发布。
- [ ] B3 `git tag -l` 与 `git ls-remote --tags` 的 tag 不含旧树。
- [ ] B4 提交作者信息不含真实姓名/邮箱（如需要）。

## C. 可验证性

- [ ] C1 每个二进制都有 SHA256 并写入 `SHA256SUMS`。
- [ ] C2 每个二进制都有构建说明（仓库 + commit + 工具链 + 参数）。
- [ ] C3 GPL 组件的对应源码可得（upstream 固定 commit 或本库内）。
- [ ] C4 README 的「已验证 / 未验证」与文档一致。

## D. 文本

- [ ] D1 README 首屏有授权设备限定 + 禁止用途链接。
- [ ] D2 `docs/AUTHORIZED-USE.md`、`docs/RISK-AND-LEGAL.md`、`SECURITY.md`、`NOTICE.md` 全部存在且链接有效。
- [ ] D3 没有「通用」「任意设备」「免检测」「过检测」「永久 root」这类表述。
- [ ] D4 「每 boot 一次」「无 fastboot」「恢复只有安全模式/adb/恢复出厂」写进了 README。

## E. GitHub 设置

- [ ] E1 账号已开 2FA。
- [ ] E2 公开仓 Settings → Code security：**Push Protection** 已开。
- [ ] E3 Secret scanning 已开（含 push protection）。

> 实测（2026-12-12）：**私有仓不支持 secret scanning**，API 返回 `422 Secret scanning is not available for this repository.`。
> 也就是说，公开前的唯一防线是本地扫描（本文件 A/B 段 + CONTENT-POLICY §3）；Push Protection 只能保护**公开之后**的推送。
> 顺序因此固定为：本地扫描干净 → 公开首发布 → 立刻开 Push Protection。
- [ ] E4 Actions 不允许来自 fork 的 PR 自动运行（Settings → Actions → Fork pull request workflows）。
- [ ] E5 分支保护：main 禁止 force-push（或明确接受）。
- [ ] E6 仓库描述与 topics 不含敏感词。

## F. 发布后

- [ ] F1 用未登录浏览器打开仓库，确认没有意外可见的敏感内容。
- [ ] F2 `git clone` 到临时目录，跑一遍 README 的「快速导航」，确认链接与脚本可用。
- [ ] F3 记录发布时间、commit、发布范围（用于日后撤回）。

## G. 撤回预案

- [ ] G1 明确「发现问题时先 private 化，再修，再公开」的流程。
- [ ] G2 二进制 Release 可单独下架而不影响仓库代码。
- [ ] G3 保留一份私有镜像（`git clone --mirror`）以便追溯。
