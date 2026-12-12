# 临时 root 下的 Vector(LSPosed) 手册

> 前置：已用 [临时 root 手册](ROOT_临时root手册.md) 拿到 root；模块 `zygisksu` + `zygisk_vector` 已安装；`org.matrix.vector.manager` 已装。
> 状态：本机实测通过（Vector 2.2 / 3080 / API 102，健康三项全绿，自建 Xposed 模块 hook 生效）。
> 另一套框架（LSPosed）的「框架在跑但管理器没装」见 [LSPosed 管理器：安装与激活验证](LSPOSED_管理器安装与激活验证.md)。

## 0. 一句话

临时 root 下 Vector **不会自启**，也没有 boot 阶段跑 sepolicy。每次开机后必须按固定顺序把 monitor → sepolicy → daemon → zygote 依次拉起；顺序错了会出现「管理器显示未激活」或「显示异常」。

脚本：`scripts/enable-vector.sh`（部署到 `/data/local/tmp/enable-vector.sh`）。

## 1. 启动序列（顺序不能改）

```sh
adb shell "su -c 'sh /data/local/tmp/enable-vector.sh'"
```

| 步 | 命令 | 为什么必须这样 |
|---|---|---|
| 1 | `ksud sepolicy apply /data/adb/modules/zygisksu/sepolicy.rule` | 缺这条时 zygote 没有 `adb_data_file` 的 search，远程 dlopen 报 `library "/data/adb/neozygisk/lib64/libzygisk.so" not found` |
| 2 | `ksud sepolicy apply /data/adb/modules/zygisk_vector/sepolicy.rule` | 提供 `xposed_file` / `xposed_data` 类型与 `allow * xposed_data {file dir} *` |
| 3 | `chcon u:object_r:xposed_data:s0 .../zygisk_vector/manager.apk` | 见 §2 根因一 |
| 4 | 在模块目录 `nohup ./bin/zygisk-ptrace64 monitor &` | 负责注入 zygote，并在 zygote 重启后自动重注入 |
| 5 | 先杀旧 `vectord`，再 `nohup sh <模块>/service.sh &`（**绝对路径**） | `service.sh` 首行 `MODDIR="${0%/*}"`，相对路径会报 `Not a directory`；先杀是因为见 §2 根因二 |
| 6 | `kill -9 $(pidof zygote64)` | 让 system_server 从「已被注入的 zygote」重新 fork，否则健康项「系统框架 未注入」 |

成功判据（logcat）：

```
VectorDaemon: Vector daemon started: lateInject=false, proxy=serial
VectorNative: Injected Vector framework into system_server.
```

## 2. 「未激活」的两个根因（都实测过）

### 根因一：manager.apk 的 SELinux 标签

`untrusted_app` 读模块目录下的 `manager.apk` 被拒：

```
avc: denied { read } for path=".../manager.apk" scontext=u:r:untrusted_app:s0
    tcontext=u:object_r:adb_data_file:s0 tclass=file permissive=0
```

框架侧 `ParasiticManagerHooker.start()` 第二行就是 `VectorServiceClient.openManagerApk()`，失败即抛 `NullPointerException`，管理器永远拿不到 daemon binder（日志：`splash: no daemon binder after 2500ms` + `IllegalStateException: Daemon is not active`）。

修法：`chcon u:object_r:xposed_data:s0 manager.apk`。不要为此放宽整个 `adb_data_file`，那会削弱暴露面收敛效果。

### 根因二：sepolicy 是运行时补丁，老进程的 AVC 缓存不刷新

`ksud sepolicy apply` 直接改内核 policydb，**不产生 policy-reload 通知**。已在跑的进程（尤其 daemon）会把「dex2oat → dex2oat_exec 没有 execute_no_trans」缓存成否，之后再 apply 多少次都返回 false。

判据（自证）：用**新建进程**调 `SELinux.checkSELinuxAccess("u:r:dex2oat:s0","u:object_r:dex2oat_exec:s0","file","execute_no_trans")` 返回 true，而 daemon 的同名检查返回 false —— 差别只在进程新旧。

修法：**sepolicy 必须在 daemon 启动前打，或打完重启 daemon**。

## 3. 管理器侧的正常表现

- 首页顶栏：`Vector 已激活`（2.2 · 3080 · API 102）
- 系统状态页：SELinux 策略已加载 / 系统框架已注入 / Dex 优化器包装 支持
- 模块页：能列出已装模块、开关、Scope
- CLI：`cli status`、`cli modules ls`、`cli scope ls <pkg>`

## 4. 结构性限制（不是配置问题）

| 限制 | 原因 | 后果 |
|---|---|---|
| 不能开机自启 | 临时 root 在 zygote 之后才存在，注入窗口已关 | 每次开机手动跑一次脚本 |
| 重启框架必崩音频 | QTI AGM 注册在热重启时失败 | 先打音频补丁（见 [音频文档](AUDIO_HAL_软重启修复.md)） |
| 与「隐藏管理器」冲突 | exp 硬依赖管理器包；Vector UI 也要 manager 装着 | 二选一，见 [暴露面收敛](HIDING_暴露面收敛.md) |

## 5. 已知噪音（无害）

```
VectorWorkarounds: Failed to bypass systemui_is_cached flag (NoSuchFieldException ... FeatureFlagsImpl)
java.net.SocketTimeoutException: failed to connect to /1.1.1.1
```

后者是 GitHub 数据源不通，与激活无关。
