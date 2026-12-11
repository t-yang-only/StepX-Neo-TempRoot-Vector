#!/system/bin/sh
# 前置条件：目标设备已由持有人在本人设备上取得临时 root。
# 本脚本不提供取得 root 的手段，不下载、不生成任何提权代码。
# 适用范围见 docs/AUTHORIZED-USE.md；对他人设备使用不在授权范围内。
VAI=/vendor/etc/audio/vendor_audio_interfaces.xml
P=/data/local/tmp/vai_patched.xml
setenforce 0 2>/dev/null
awk '/<library/{name=$0}{ln=$0; if(name~/agmservice/||name~/palservice/) gsub(/mandatory="true"/,"mandatory=\"false\"",ln); print ln}' "$VAI" > "$P"
chcon u:object_r:vendor_configs_file:s0 "$P" 2>/dev/null
umount "$VAI" 2>/dev/null
mount --bind "$P" "$VAI" && echo BIND=ok || echo BIND=fail
setenforce 1 2>/dev/null
echo "true=$(grep -c 'mandatory="true"' $VAI) false=$(grep -c 'mandatory="false"' $VAI)"
ls -Z "$P"
