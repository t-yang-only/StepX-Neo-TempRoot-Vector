# NOTICE · 第三方组件、许可与排除项

## 第三方组件与许可

| 组件 | 位置 | 许可 | 说明 |
|---|---|---|---|
| [woshigenm / CVE-2026-99491-FANXIAOCHAO](https://github.com/woshigenm/CVE-2026-99491-FANXIAOCHAO) | 引用其方法与结构 | **GPL-2.0** | 利用链上游源码与根因分析 |
| [wsztdd-ui / StepX-Neo-CVE-2026-99491](https://github.com/wsztdd-ui/StepX-Neo-CVE-2026-99491) | 目录组织与方法参考 | **GPL-2.0** | 设备适配层的公开研究记录 |
| [TianSC7 / StepX-Neo-TempRoot-Vector](https://github.com/TianSC7/StepX-Neo-TempRoot-Vector/tree/docs/gms-temporary-play-store) | GMS overlay 方法与文档结构参考（commit `85e663b`） | **GPL-2.0** | 本库 GMS 文档基于其 `docs/GMS_临时系统化.md` 整理；补充段为本机实测 |
| KernelSU / SukiSU（内核模块） | 由用户自备（本库不发布） | **GPL-2.0** | 预编译模块遵循其项目许可 |
| NeoZygisk（JingMatrix） | 第三方模块 | 按其仓库许可 | Zygote 注入实现 |
| Vector（JingMatrix） | 第三方模块 | 按其仓库许可 | Xposed 兼容框架 |
| Zygisk-Next | 第三方模块 | 按其仓库许可 | Zygisk 实现 |
| jing032-ai/pd2505-oneroot | 未收录 | GPL-2.0（据上游声明） | 一键壳 App 的参考实现 |

> 本仓库自有部分（整理、适配脚本、文档）以 **GPL-2.0** 发布。第三方组件各自遵循原始许可；本仓库不重新许可它们。
>
> **本仓库不分发上述任何项目的代码或二进制**；引用仅为署名、许可标识与方法来源说明。

## 明确不随库分发的内容

| 内容 | 原因 | 如何自备 |
|---|---|---|
| `update.zip`（完整 OTA） | 厂商固件版权 + 体积 | 从设备/官方渠道获取 |
| `boot.img` / `Image` | 厂商内核二进制（版权） | 从自己的 OTA `payload.bin` 提取 |
| `vmlinux.elf` / `vmlinux.btf` | 由厂商内核派生的符号/BTF | 用 kallsyms 从 `Image` 恢复 |
| 管理器 `ksud` / `manager.apk` | 专有 | `prepko.sh` 运行时从你自己的管理器提取 |
| GMS/GApps 载荷（MindTheGapps 等） | Google/第三方版权 | 从官方/项目渠道自行取得，自行确认许可 |
| 设备运行日志 / 未脱敏截图 | 含序列号/路径/账号，隐私 | 无（不公开） |

## 本机固件与产物校验（供自备核对）

```
Kernel release : 6.12.58-android16-6-g6eb1fd3c6de8-ab33-4k

boot.img       : cec2dc146260d44742e205a1bc1ad075440156bb99ddb03d336d1eccd80406c2
Image          : 3798174524b68b36f591d6a4617b9ae7ae2a24c05711842b1d8ba9c37e634ac3
vmlinux.elf    : 2047e936f2924ab3e35ecfaff11872c0daba0a80ebc96ab70525a810ec5c64f3
ko-syms.txt    : f1b070fb008657b51fd46fd6b81fb909ab103a6e36a0ddac629073746f2d00cb
profile.json   : a53647563d35d361f20c0dc020e9acbedb67b31d8be42967c555fb9456ae40e2
```

> 上述哈希由本地 `SHA256SUMS.txt` 汇总（该文件不入库），随内容更新时同步修订。

## 脱敏说明

公开前已移除或替换：设备 ADB 序列号、个人绝对路径、内网地址、运行时日志、账号信息。
技术内容（内核地址、符号、偏移、CVE 编号）保留，以保证可复现性——这些数据换设备/换内核版本即失效。

本库公开的 4 张实机截图已裁掉顶部 150 px 状态栏、重编码为无元数据的 PNG；KernelSU 截图中的内核串与系统指纹由持有人打码，Vector 截图未转载第三方贡献者头像。清单与 SHA-256 见 `docs/EVIDENCE.md`。

## 版权归属

「StepX」「PZ261A」「KernelSU」「Vector」「NeoZygisk」「Zygisk-Next」等名称与商标归各自权利人。本仓库与上述厂商/项目无隶属关系，未获其背书。文档中的界面截图为设备持有人在自己设备上拍摄的事实记录，不包含上述项目的源代码；界面、图标与商标归各自权利人，仅用于说明兼容性状态。
