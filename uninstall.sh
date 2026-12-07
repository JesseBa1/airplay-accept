#!/bin/sh
# 卸载：停止并移除登录自启
LABEL="com.local.airplay-accept"

launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"

echo "已卸载开机自启。"
echo "如果不再使用，请到 系统设置 > 隐私与安全性 > 辅助功能 里删除 airplay-accept。"
