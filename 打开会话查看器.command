#!/bin/bash
# 双击运行：启动本地只读会话查看器，并在浏览器中打开。关闭这个终端窗口即退出。
cd "$(dirname "$0")" || exit 1
exec python3 viewer.py "$@"
