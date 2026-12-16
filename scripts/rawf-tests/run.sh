#!/usr/bin/env bash
# 由模板克隆执行。项目参数相对调用者解析，测试资产相对本文件解析。
set -eu
exec python3 -IB "$(dirname -- "${BASH_SOURCE[0]}")/suite.py" "$@"
