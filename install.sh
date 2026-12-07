#!/bin/sh
# 安装为登录后自动运行。请先自己执行 build.sh，并在
# 系统设置 > 隐私与安全性 > 辅助功能 中勾选 airplay-accept 二进制。
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
PLIST="$HOME/Library/LaunchAgents/com.local.airplay-accept.plist"
LABEL="com.local.airplay-accept"
UID_NUM="$(id -u)"

mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
sed "s#__DIR__#$DIR#g" "$DIR/com.local.airplay-accept.plist" > "$PLIST"

launchctl bootout "gui/$UID_NUM/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$UID_NUM" "$PLIST"

echo "已安装并启动: $LABEL"
echo "日志: $HOME/Library/Logs/airplay-accept.log"
