#!/bin/sh
# 构建 universal 二进制（Intel x86_64 + Apple Silicon arm64）
set -e
cd "$(dirname "$0")"
OUT="${OUT:-airplay-accept}"
mkdir -p "$(dirname "$OUT")"
clang -fobjc-arc -O2 -Wall -Wextra \
    -arch x86_64 -arch arm64 \
    -framework Foundation -framework AppKit -framework ApplicationServices \
    -o "$OUT" airplay-accept.m
echo "已编译: $(pwd)/$OUT"
lipo -info "$OUT" 2>/dev/null || true
