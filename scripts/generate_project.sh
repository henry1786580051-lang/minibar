#!/bin/zsh
set -euo pipefail

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "缺少 XcodeGen。请先运行：brew install xcodegen" >&2
  exit 1
fi

xcodegen generate
echo "已生成 Minibar.xcodeproj"
