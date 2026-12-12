# 精确载荷与校验（Artifacts）

本文件记录“文件是什么、哈希是多少、从哪来”，**不承载文件**。载荷本身按 [CONTENT-POLICY](../docs/CONTENT-POLICY.md) 的 B 类处理：只在私有层留档，公开库只发布哈希与获取方式。

## 1. 必需载荷（与 `artifacts.sha256` 对应）

| 路径 | 大小 | SHA-256 | 角色 / 来源 | 本库分发 |
|---|---:|---|---|---|
| `artifacts/exp` | 556,704 B | `d1109c7223060d87e4ddd8ffcea5f66d3e4426d42743218f812ff371064bdaab` | CVE-2026-99491 的 ab33 配对构建；在 `StepX-oneroot-3.33-ab33.apk` 的 `assets/exp` 中同哈希。来源：[wsztdd-ui/StepX-Neo-CVE-2026-99491](https://github.com/wsztdd-ui/StepX-Neo-CVE-2026-99491) / 上游 [woshigenm/CVE-2026-99491-FANXIAOCHAO](https://github.com/woshigenm/CVE-2026-99491-FANXIAOCHAO)。 | 否 |
| `artifacts/kernelsu.ko` | 500,656 B | `67c5d9e9026c52ff4c9b2e681aa81d1884160282ecef71bfa72f53e7a8c211e7` | **主路径模块**；与 `device/ko-syms.txt`（261 符号）同源。在 `StepX-oneroot-3.33-ab33.apk` 的 `assets/kernelsu.ko` 中同哈希。 | 否 |
| `artifacts/managers/KernelSU_v3.3.1_32680-release.apk` | 13,637,206 B | `b4a059ace71de2fa65cc7f12b1c58d55fc23ab25e057ee4230ce779742abe450` | 官方 KernelSU v3.3.1 (32680)；含 `lib/arm64-v8a/libksud.so`（4,990,848 B）。来源：[tiann/KernelSU](https://github.com/tiann/KernelSU) release。 | 否 |
| `artifacts/modules/Vector-v2.2-3080-Release.zip` | 9,316,843 B | `9ee8323575d615f7b3f1076ff60b2a63a49390ef11881b52632311a37f6f79cc` | Vector v2.2 (3080)；上游 [JingMatrix/Vector](https://github.com/JingMatrix/Vector)。 | 否 |
| `artifacts/modules/NeoZygisk-v2.4-289-release.zip` | 2,401,208 B | `93a1425c67bb89f58a0dcb9fc823ec93f6472214f221e667a70b67c6a6e061a1` | NeoZygisk v2.4 (289)；上游 [JingMatrix/NeoZygisk](https://github.com/JingMatrix/NeoZygisk)。 | 否 |

> `artifacts.sha256` 只列这 5 个必需文件。校验时先按 §3 放置，再在仓库根执行 `sha256sum -c environment/artifacts.sha256`。

## 2. 生成物与非主路径文件

| 路径 / 文件 | 大小 | SHA-256 | 用途 / 结论 | 是否进 `artifacts.sha256` |
|---|---:|---|---|---|
| `artifacts/kernelsu_mgr.ko` | 404,928 B | `7e25d68419d08535d35e3630d9f0ff1a08e97a7026d36e878991eecb13554d9f` | `prepko.sh` 从管理器抽出的模块。**与 `device/ko-syms.txt`（261 符号）不是同一套**；把它写进 `ko.path` 会让 `exp` 报 `ko-syms precheck failed rc=2`。只作回退，不作主路径。 | 否（生成物） |
| `StepX-oneroot-3.33-ab33.apk` | 410,084 B | `b35f774dbb471ad9833eaa8c705189e6695a5071fc31d6b3fcfa6b11a2d573b5` | 本机留档的一键 APK；内含 `assets/exp`、`assets/kernelsu.ko`、`assets/ko-syms-kernelsu.txt`、`assets/profile.json`。只用于核对载荷来源，不作为推荐安装方式。 | 否 |
| `KernelSU-repacked.apk` | 13,887,257 B | `0e0d11a378795b9a4e9c4970b979e1fd4a3b05a0b38bc9a4d64c7b5a29c10398` | 换包名重签的试错品；能装、exp 能识别，但管理器界面打不开。**不要使用。** | 否 |
| `Vector-manager.apk` | 3,195,898 B | `101eaeec360106f9e8aa156b3f2c7695630ff918b0d56c416782ab62985cb005` | 从 Vector 模块中提取的管理器；重装/对照用。 | 否 |
| `NeoZygisk-v2.4-289-debug.zip` | 4,550,312 B | `7003d07321c910de8d2e7bb7aff745498598c53292a3dff1489ac20336c10b4c` | 同版本的 debug 构建，用于 tracer 失败对照；主路径用 release。 | 否 |
| `kernelsu_nova_android16-6.12.ko` | 653,664 B | `241bf2b96863e6dd9fb7169867b80eab659d87e9d29f18ca9e2b744419e42553` | 参考库附带的另一套 6.12 内核模块；不与本库 261 符号主路径配对。 | 否 |

### 2.1 `kernelsu_mgr.ko` 的配对陷阱

`prepko.sh` 会执行 `ksud debug extract-binary android16-6.12_kernelsu.ko`，产物通常是 404,928 B；同一管理器里 `device/ko-syms.txt` 的 261 个符号则对应 500,656 B 的 `kernelsu.ko`。两者不是同一构建，混配会在 `exp` 的符号预检处失败。

工作路径固定为：

```text
exp (d1109c72…) + kernelsu.ko (67c5d9e9…) + ko-syms.txt (f1b070fb…)
```

`prepko.sh` 仍然需要跑：它提供 `ksud`、`profile.<manager>.json`，并让 `finish.sh` 有可用的 `ksud`。但它写出的 `ko.path` 默认指向 `kernelsu_mgr.ko`，点火前必须覆盖：

```sh
adb shell "echo /data/local/tmp/oneroot/kernelsu.ko > /data/local/tmp/oneroot/ko.path"
adb shell "cat /data/local/tmp/oneroot/ko.path"
# 期望：/data/local/tmp/oneroot/kernelsu.ko
```

`scripts/finish.sh` 已改为优先使用 `kernelsu.ko`，只有它缺失时才回退到 `kernelsu_mgr.ko`。

## 3. 放置

`artifacts/` 被 `.gitignore` 整目录忽略；不要提交其中任何文件。

```text
artifacts/
  exp
  kernelsu.ko
  managers/
    KernelSU_v3.3.1_32680-release.apk
  modules/
    Vector-v2.2-3080-Release.zip
    NeoZygisk-v2.4-289-release.zip
```

## 4. 校验与预检

```sh
# 1) 哈希（在仓库根执行，artifacts/ 已按 §3 放置）
sha256sum -c environment/artifacts.sha256

# 2) 只做本地文件校验，不需要设备
ARTIFACTS_DIR="$PWD/artifacts" sh environment/preflight.sh --local-only --full

# 3) 接上设备后的完整预检（只读，不提权、不推送）
ARTIFACTS_DIR="$PWD/artifacts" sh environment/preflight.sh --full --check-ko-path

# 4) 跑完 prepko.sh 后额外核对生成物（会提示 404,928 B 的配对陷阱）
ARTIFACTS_DIR="$PWD/artifacts" sh environment/preflight.sh --post-prepko
```

预检失败时按输出逐项修；它不会执行 `exp`、不会写设备、不会改分区。

## 5. 来源、许可与边界

- `exp` 与 `kernelsu.ko`：CVE-2026-99491 上游 / 参考库，GPL-2.0；本库只记录哈希，不分发文件。
- 管理器 APK、Vector、NeoZygisk：各自遵循上游许可；本库只记录版本、来源与哈希，不重新许可、不再分发。
- 一键 APK、repacked APK、模块 zip 属 B 类；不随公开库分发，也不作为推荐路径。
- 只对本人拥有并有权处置的设备使用；换机型、换固件、换内核后，这些哈希不再构成可复现承诺。
