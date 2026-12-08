#!/usr/bin/env bash
# Build dist/six-rules.zip for uploading to claude.ai / ChatGPT.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p dist
rm -f dist/six-rules.zip
zip -qr dist/six-rules.zip six-rules -x '*.DS_Store'
echo "ok dist/six-rules.zip"
