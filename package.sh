#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
APP_NAME="Mac Clipboard"
BUILD_DIR="${MAC_CLIPBOARD_BUILD_DIR:-${CLIPBOARD_WIN_BUILD_DIR:-$HOME/Library/Caches/MacClipboardBuild}}"
RELEASE_DIR="${MAC_CLIPBOARD_RELEASE_DIR:-${CLIPBOARD_WIN_RELEASE_DIR:-release}}"
APP="$BUILD_DIR/$APP_NAME.app"

./build.sh release

mkdir -p "$RELEASE_DIR"

STAGE="$(mktemp -d "$RELEASE_DIR/.package.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
mkdir "$STAGE/contents"
ditto "$APP" "$STAGE/contents/$APP_NAME.app"
ln -s /Applications "$STAGE/contents/Applications"

DMG_NAME="Mac-Clipboard-$VERSION.dmg"
if diskutil image create from --help 2>&1 | grep -q -- '--volumeName'; then
    diskutil image create from --format UDZO --volumeName "$APP_NAME" \
        "$STAGE/contents" "$STAGE/$DMG_NAME" >/dev/null
else
    hdiutil create -volname "$APP_NAME" -srcfolder "$STAGE/contents" \
        -ov -format UDZO "$STAGE/$DMG_NAME" >/dev/null
fi
hdiutil verify "$STAGE/$DMG_NAME" >/dev/null
mv -f "$STAGE/$DMG_NAME" "$RELEASE_DIR/$DMG_NAME"
(cd "$RELEASE_DIR" && shasum -a 256 "$DMG_NAME" > SHA256SUMS.txt)

touch "$RELEASE_DIR/.metadata_never_index"

echo "Packaged:"
ls -lh "$RELEASE_DIR"
