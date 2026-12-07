#!/bin/sh
# 一键安装：登录后自动接受 AirPlay 投屏确认
set -e
cd "$(dirname "$0")"

LABEL="com.local.airplay-accept"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
BIN="$(pwd)/airplay-accept"

echo "=================================="
echo "  AirPlay 自动接受 — 安装"
echo "=================================="
echo

if [ ! -f "$BIN" ]; then
    echo "✗ 没找到 airplay-accept。"
    echo "  请确认压缩包已完整解压，并且和本脚本在同一个文件夹里。"
    exit 1
fi

# 从浏览器下载的文件会带隔离标记，先去掉，避免“无法打开”
xattr -d com.apple.quarantine "$BIN" 2>/dev/null || true
chmod +x "$BIN"

echo "1/3 正在注册开机自启…"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
sed -e "s#__DIR__#$(pwd)#g" -e "s#__HOME__#$HOME#g" \
    com.local.airplay-accept.plist > "$PLIST"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
launchctl kickstart -k "gui/$(id -u)/$LABEL" 2>/dev/null || true

echo "2/3 正在打开「辅助功能」设置…"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility" 2>/dev/null || true

echo "3/3 完成。"
echo
echo "──────────────────────────────────"
echo "还差最后一步（只需做一次）："
echo
echo "  在刚打开的「辅助功能」窗口里："
echo "  1. 点左下角的 ＋"
echo "  2. 选中这个文件："
echo "     $BIN"
echo "  3. 把开关打开"
echo
echo "授权后日志出现「就绪」就生效了："
echo "  tail -f $HOME/Library/Logs/airplay-accept.log"
echo
echo "提示：解压后的文件夹不要挪动，移动后需要重新授权。"
echo "──────────────────────────────────"
