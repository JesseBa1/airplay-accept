#!/bin/sh
set -e
cd "$(dirname "$0")"
clang -fobjc-arc -O2 -Wall -Wextra \
    -framework Foundation -framework AppKit -framework ApplicationServices \
    -o airplay-accept airplay-accept.m
echo "已编译: $(pwd)/airplay-accept"
