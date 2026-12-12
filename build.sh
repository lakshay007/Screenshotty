#!/bin/zsh
# Builds build/Screenshotty.app.
#   ./build.sh install   also copies it to /Applications and launches it
#   ./build.sh dmg       also packs it into build/Screenshotty-<version>.dmg, for a GitHub release
#
# The app is signed ad hoc unless SIGN_IDENTITY names a "Developer ID Application" certificate in your keychain.
# With NOTARY_PROFILE as well (a profile saved by `xcrun notarytool store-credentials`), `dmg` also has the
# disk image notarized by Apple and staples the ticket, so downloaded copies open without a Gatekeeper warning.
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Screenshotty.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

# Use the SDK that ships with the active toolchain; `xcrun` can pick a newer one the compiler can't read.
SDK="$(xcode-select -p)/SDKs/MacOSX.sdk"
[[ -d "$SDK" ]] || SDK="$(xcrun --show-sdk-path)"

swiftc -O -sdk "$SDK" -target "$(uname -m)-apple-macos14.0" \
    -o "$APP/Contents/MacOS/Screenshotty" Sources/*.swift
cp Info.plist "$APP/Contents/Info.plist"

if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
else
    codesign --force --sign - "$APP"
fi
echo "Built $APP"

case "${1:-}" in
install)
    pkill -x Screenshotty || true
    rm -rf /Applications/Screenshotty.app
    cp -R "$APP" /Applications/
    open /Applications/Screenshotty.app
    echo "Installed and launched /Applications/Screenshotty.app"
    ;;
dmg)
    VERSION="$(plutil -extract CFBundleShortVersionString raw Info.plist)"
    DMG="build/Screenshotty-$VERSION.dmg"
    STAGE="$(mktemp -d)"
    trap 'rm -rf "$STAGE"' EXIT
    # The app next to a link to /Applications, so installing is one drag.
    cp -R "$APP" "$STAGE/"
    ln -s /Applications "$STAGE/Applications"
    rm -f "$DMG"
    hdiutil create -quiet -volname "Screenshotty" -srcfolder "$STAGE" -fs HFS+ -format UDZO "$DMG"

    if [[ -n "${SIGN_IDENTITY:-}" ]]; then
        codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG"
        if [[ -n "${NOTARY_PROFILE:-}" ]]; then
            xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
            xcrun stapler staple "$DMG"
        fi
    fi
    echo "Packed $DMG"
    ;;
esac
