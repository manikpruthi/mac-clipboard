#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
APP_NAME="Clipboard Win"
BUILD_DIR="${CLIPBOARD_WIN_BUILD_DIR:-$HOME/Library/Caches/ClipboardWinBuild}"
RELEASE_DIR="release"
APP="$BUILD_DIR/$APP_NAME.app"

./build.sh release

mkdir -p "$RELEASE_DIR"

STAGE="$(mktemp -d "$RELEASE_DIR/.package.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
mkdir "$STAGE/contents"
ditto "$APP" "$STAGE/contents/$APP_NAME.app"
ln -s /Applications "$STAGE/contents/Applications"

diskutil image create from --format UDZO --volumeName "$APP_NAME" \
    "$STAGE/contents" "$STAGE/Clipboard-Win-$VERSION.dmg" >/dev/null
hdiutil verify "$STAGE/Clipboard-Win-$VERSION.dmg" >/dev/null
mv -f "$STAGE/Clipboard-Win-$VERSION.dmg" "$RELEASE_DIR/Clipboard-Win-$VERSION.dmg"

touch "$RELEASE_DIR/.metadata_never_index"

echo "Packaged:"
ls -lh "$RELEASE_DIR"
