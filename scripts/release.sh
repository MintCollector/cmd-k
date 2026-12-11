#!/bin/bash
# Builds an Apple silicon (arm64) Cmd-K.app, signs it with "CmdK Release Signing", zips it and publishes it
# as a GitHub release tagged v<version>. The version is CFBundleShortVersionString in
# Resources/Info.plist: bump it there and commit before releasing.
# Every release must use the same certificate, or users lose the Accessibility grant on update.
# Run via: make release      (DRY_RUN=1 builds the zip but doesn't tag or publish)
set -euo pipefail

cd "$(dirname "$0")/.."
PLIST=Resources/Info.plist
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
TAG="v$VERSION"
OUT=build/release
APP="$OUT/Cmd-K.app"
ZIP="$OUT/Cmd-K-$VERSION.zip"
DRY_RUN="${DRY_RUN:-}"
IDENTITY="CmdK Release Signing"
KEYCHAIN="$HOME/Library/Keychains/cmdk-release.keychain-db"

die() { echo "release: $*" >&2; exit 1; }

if [ -z "$DRY_RUN" ]; then
    [ -z "$(git status --porcelain --untracked-files=no)" ] || die "the working tree has changes; commit them first"
    [ "$(git branch --show-current)" = main ] || die "release from main"
    git fetch --quiet origin main --tags
    [ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] || die "main isn't the same as origin/main; push or pull first"
    ! git rev-parse -q --verify "refs/tags/$TAG" >/dev/null || die "$TAG already exists; bump CFBundleShortVersionString in $PLIST"
    gh auth status >/dev/null 2>&1 || die "gh isn't logged in; run: gh auth login"
fi

[ -e "$KEYCHAIN" ] || die "no $KEYCHAIN; run: make release-cert (first release only; after that, restore the backup)"
security unlock-keychain -p "$(security find-generic-password -s cmdk-release-keychain -w)" "$KEYCHAIN"

echo "== Testing"
scripts/check-design-test.sh
scripts/check-design.sh
swift test

echo "== Building Cmd-K $VERSION (arm64)"
swift build -c release --arch arm64 --product CmdK
BIN="$(swift build -c release --arch arm64 --show-bin-path)"

rm -rf "$OUT" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN/CmdK" "$APP/Contents/MacOS/CmdK"
cp "$PLIST" "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(git rev-list --count HEAD)" "$APP/Contents/Info.plist"

codesign --force --keychain "$KEYCHAIN" --sign "$IDENTITY" "$APP"
codesign -d -r- "$APP" 2>&1 | grep designated
lipo -info "$APP/Contents/MacOS/CmdK"

ditto -c -k --keepParent "$APP" "$ZIP"
SHA="$(shasum -a 256 "$ZIP" | cut -d' ' -f1)"
echo "== $ZIP"
echo "sha256 $SHA"

if [ -n "$DRY_RUN" ]; then
    echo "DRY_RUN: not tagging or publishing"
    exit 0
fi

NOTES="$OUT/notes.md"
cat > "$NOTES" <<EOF
## Install

1. Download **Cmd-K-$VERSION.zip**, unzip it, and move **Cmd-K.app** to Applications.
2. Open it. macOS blocks it the first time, because it isn't notarized by Apple.
   Click **Done** (not Move to Trash), then go to **System Settings › Privacy & Security** and click **Open Anyway**.
   Or, in Terminal: \`xattr -dr com.apple.quarantine /Applications/Cmd-K.app\`
3. Turn on **Cmd-K** in **System Settings › Privacy & Security › Accessibility**.

**Updating:** quit Cmd-K, replace the app, open it. The Accessibility permission carries over.

Apple silicon only (M1 or later), macOS 14 or later.

sha256 \`$SHA\`
EOF

echo "== Publishing $TAG"
git tag -a "$TAG" -m "Cmd-K $VERSION"
git push origin "$TAG"
gh release create "$TAG" "$ZIP" --title "Cmd-K $VERSION" --notes-file "$NOTES" --generate-notes
