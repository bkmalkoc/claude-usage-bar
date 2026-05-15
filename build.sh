#!/usr/bin/env bash
# One-shot Release build. Run from repo root.
set -euo pipefail

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "xcodegen not found. Install with: brew install xcodegen" >&2
  exit 1
fi

xcodegen generate
xcodebuild -scheme ClaudeUsageBar -configuration Release -derivedDataPath build -quiet

APP="build/Build/Products/Release/ClaudeUsageBar.app"
if [[ ! -d "$APP" ]]; then
  echo "Build did not produce $APP" >&2
  exit 1
fi

echo "Built: $APP"
echo "Run:   open \"$APP\""
