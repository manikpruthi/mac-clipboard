#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="MacClipboard"
BUNDLE_NAME="Mac Clipboard"
BUILD_DIR="${MAC_CLIPBOARD_BUILD_DIR:-${CLIPBOARD_WIN_BUILD_DIR:-$HOME/Library/Caches/MacClipboardBuild}}"
APP="$BUILD_DIR/$BUNDLE_NAME.app"
MODE="${1:-debug}"

SDK="$(xcrun --show-sdk-path)"
MIN_MACOS="14.0"

if [ "$MODE" = "release" ] || [ "$MODE" = "--release" ]; then
    OPTIMIZATION=(-O -whole-module-optimization)
else
    OPTIMIZATION=(-Onone -g)
fi

SOURCES=()
while IFS= read -r file; do SOURCES+=("$file"); done < <(find Sources -name '*.swift' | sort)

mkdir -p "$BUILD_DIR"
STAGE="$(mktemp -d "$BUILD_DIR/.build.XXXXXX")"
STAGED_APP="$STAGE/$BUNDLE_NAME.app"
PREVIOUS="$STAGE/previous.app"
cleanup() {
    if [ -e "$PREVIOUS" ] && [ ! -e "$APP" ]; then
        mv "$PREVIOUS" "$APP" || return
    fi
    rm -rf "$STAGE"
}
trap cleanup EXIT
mkdir -p "$STAGED_APP/Contents/MacOS" "$STAGED_APP/Contents/Resources"

# Default to Apple Silicon (arm64) only.
ARCHS_RAW="${MAC_CLIPBOARD_ARCHS:-${CLIPBOARD_WIN_ARCHS:-arm64}}"
read -r -a ARCHS <<< "$ARCHS_RAW"
if [ "${#ARCHS[@]}" -eq 0 ]; then
    echo "error: no target architectures specified" >&2
    exit 1
fi

PIDS=()
BINARIES=()
for ARCH in "${ARCHS[@]}"; do
    OUT="$STAGE/$APP_NAME-$ARCH"
    BINARIES+=("$OUT")
    echo "Compiling ${#SOURCES[@]} Swift files for $ARCH-apple-macos$MIN_MACOS ($MODE)…"
    swiftc -swift-version 6 -sdk "$SDK" -target "$ARCH-apple-macos$MIN_MACOS" "${OPTIMIZATION[@]}" \
        -module-cache-path "$BUILD_DIR/ModuleCache-$ARCH" \
        "${SOURCES[@]}" -o "$OUT" &
    PIDS+=($!)
done

FAILED=0
for PID in "${PIDS[@]}"; do
    wait "$PID" || FAILED=1
done
if [ "$FAILED" -ne 0 ]; then
    echo "error: compilation failed for at least one architecture" >&2
    exit 1
fi

if [ "${#BINARIES[@]}" -eq 1 ]; then
    cp "${BINARIES[0]}" "$STAGED_APP/Contents/MacOS/$APP_NAME"
else
    lipo -create "${BINARIES[@]}" -output "$STAGED_APP/Contents/MacOS/$APP_NAME"
fi

cp Resources/Info.plist "$STAGED_APP/Contents/Info.plist"
printf 'APPL????' > "$STAGED_APP/Contents/PkgInfo"

# Ad-hoc signatures default to a cdhash requirement, which changes on every build and makes
# macOS forget the Accessibility grant. Pin the requirement to the bundle identifier instead so
# the grant survives rebuilds.
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' Resources/Info.plist)"
codesign --force --sign - --requirements "=designated => identifier \"$BUNDLE_ID\"" "$STAGED_APP"

codesign --verify --strict "$STAGED_APP"
lipo -info "$STAGED_APP/Contents/MacOS/$APP_NAME"
if [ -e "$APP" ]; then
    mv "$APP" "$PREVIOUS"
fi
mv "$STAGED_APP" "$APP"
touch "$BUILD_DIR/.metadata_never_index"
echo "Built $APP"
