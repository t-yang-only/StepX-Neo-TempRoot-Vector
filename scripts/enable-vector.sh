#!/system/bin/sh
# 前置条件：目标设备已由持有人在本人设备上取得临时 root。
# 本脚本不提供取得 root 的手段，不下载、不生成任何提权代码。
# 适用范围见 docs/AUTHORIZED-USE.md；对他人设备使用不在授权范围内。
# enable-vector.sh - 临时 root(stepx exp) 下把 Vector/LSPosed 拉到「已激活」的完整序列
# 前置：exp 已就绪、zygisksu + zygisk_vector 两个模块已安装、org.matrix.vector.manager 已装
MOD=/data/adb/modules/zygisk_vector
ZMOD=/data/adb/modules/zygisksu
KSUD=/data/adb/ksud
LOG=/data/local/tmp/vector_up.log
exec >>"$LOG" 2>&1
echo "=== enable-vector $(date) ==="

# 1) 两个模块的 sepolicy 都必须打（zygote 读 /data/adb 需要 search；vector 需要 xposed_* 类型）
$KSUD sepolicy apply $ZMOD/sepolicy.rule
$KSUD sepolicy apply $MOD/sepolicy.rule
echo "sepolicy rc=$?"

# 2) manager.apk 原标签 adb_data_file 被 untrusted_app 读拒 -> 重标 xposed_data（allow * xposed_data 覆盖）
chcon u:object_r:xposed_data:s0 $MOD/manager.apk && echo "chcon ok"

# 3) zygote 注入器（monitor）
if ! pidof zygisk-ptrace64 >/dev/null 2>&1; then
  cd $ZMOD || exit 1
  nohup ./bin/zygisk-ptrace64 monitor >/data/local/tmp/mon.log 2>&1 &
  echo "monitor started"
fi

# 4) daemon —— 关键：必须晚于 sepolicy 启动，否则它把「规则不存在」缓存在自己的 AVC 里
kill -9 $(pidof vectord) 2>/dev/null
sleep 1
nohup sh $MOD/service.sh >/data/local/tmp/vectord.out 2>&1 &
echo "daemon starting"
sleep 6

# 5) 让 system_server 在注入态 zygote 下重新 fork（否则健康项「系统框架未注入」）
kill -9 $(pidof zygote64)
echo "zygote restarted, waiting 25s"
sleep 25

echo "pids: vectord=$(pidof vectord) zygote64=$(pidof zygote64) system_server=$(pidof system_server)"
echo "=== done ==="
