#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

SDK="$(xcrun --show-sdk-path)"
MIN_MACOS="14.0"
ARCH="${MAC_CLIPBOARD_ARCH:-${CLIPBOARD_WIN_ARCH:-arm64}}"
BUILD_DIR="${MAC_CLIPBOARD_BUILD_DIR:-${CLIPBOARD_WIN_BUILD_DIR:-$HOME/Library/Caches/MacClipboardBuild}}"

mkdir -p "$BUILD_DIR"
STAGE="$(mktemp -d "$BUILD_DIR/.test.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT

echo "Compiling offline history & limits tests for $ARCH-apple-macos${MIN_MACOS}…"
swiftc -swift-version 6 -sdk "$SDK" -target "$ARCH-apple-macos$MIN_MACOS" \
    -module-cache-path "$BUILD_DIR/ModuleCache-test-$ARCH" \
    Sources/Models/Models.swift \
    Sources/Services/HistoryService.swift \
    Tests/HistoryRegressionTests.swift \
    -o "$STAGE/HistoryRegressionTests"

"$STAGE/HistoryRegressionTests"
