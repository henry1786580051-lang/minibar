#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

paths=(Sources Tests Config Distribution scripts .github README.md CHANGELOG.md CONTRIBUTING.md PRIVACY.md LICENSE Package.swift project.yml Minibar.xcodeproj)

patterns=(
  '/Users/[^/[:space:]]+'
  'guwenhan'
  'gho_[A-Za-z0-9]+'
  'github_pat_[A-Za-z0-9_]+'
  'sk-[A-Za-z0-9_-]{20,}'
  'BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY'
  'access[_-]?token[[:space:]]*[:=]'
  'refresh[_-]?token[[:space:]]*[:=]'
)

failed=0
for pattern in "${patterns[@]}"; do
  if rg -n --hidden -S "$pattern" "${paths[@]}" \
      -g '!scripts/verify_privacy.sh' \
      -g '!scripts/verify_release.sh' \
      -g '!*.xcuserstate' -g '!xcuserdata/**' -g '!project.xcworkspace/xcuserdata/**'; then
    failed=1
  fi
done

if [[ "$failed" -ne 0 ]]; then
  echo "Privacy audit failed: review the matches above." >&2
  exit 1
fi

echo "Privacy audit passed."
