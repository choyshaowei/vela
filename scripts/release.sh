#!/bin/bash
# Builds dist/Vela-<version>.zip and its checksum. Publishes nothing.
#
# VELA_VERSION, such as 1.2.3, replaces the version in Config/Shared.xcconfig.
# Without credentials the app is ad-hoc signed. To sign and notarize, set:
#   VELA_SIGN_IDENTITY   for example "Developer ID Application: Name (TEAMID)"
#   VELA_NOTARY_PROFILE  a profile saved with "xcrun notarytool store-credentials"
set -euo pipefail
cd "$(dirname "$0")/.."

version="${VELA_VERSION:-$(sed -n 's/^MARKETING_VERSION = //p' Config/Shared.xcconfig)}"
if ! [[ "$version" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
    echo "Not a version: $version" >&2
    exit 1
fi
build=$((BASH_REMATCH[1] * 10000 + BASH_REMATCH[2] * 100 + BASH_REMATCH[3]))
identity="${VELA_SIGN_IDENTITY:--}"
profile="${VELA_NOTARY_PROFILE:-}"
derived=build/release
app="$derived/Build/Products/Release/Vela.app"
zip="dist/Vela-$version.zip"

if [ -n "$profile" ] && [ "$identity" = "-" ]; then
    echo "Notarization needs VELA_SIGN_IDENTITY too." >&2
    exit 1
fi

mkdir -p dist
rm -f "$zip" "$zip.sha256"

settings=(
    MARKETING_VERSION="$version" CURRENT_PROJECT_VERSION="$build"
    CODE_SIGN_IDENTITY="$identity" CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO
)
[ "$identity" = "-" ] || settings+=(OTHER_CODE_SIGN_FLAGS="--options=runtime --timestamp")

xcodebuild -project Vela.xcodeproj -scheme Vela -configuration Release \
    -derivedDataPath "$derived" -destination 'generic/platform=macOS' -quiet "${settings[@]}" build

scripts/check_architectures.sh "$app"
codesign --verify --deep --strict "$app"
if grep -rqF "$HOME" "$app"; then
    echo "The app contains the path of your home folder." >&2
    exit 1
fi

if [ -n "$profile" ]; then
    upload="$derived/upload.zip"
    ditto -c -k --keepParent "$app" "$upload"
    xcrun notarytool submit "$upload" --keychain-profile "$profile" --wait
    xcrun stapler staple "$app"
else
    echo "Not notarized: people must approve Vela in System Settings the first time they open it."
fi

ditto -c -k --keepParent "$app" "$zip"
(cd dist && shasum -a 256 "Vela-$version.zip" > "Vela-$version.zip.sha256")
echo "Built $zip"
