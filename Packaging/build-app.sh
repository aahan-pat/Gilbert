#!/bin/zsh
# Builds build/Gilbert.app. Run it from anywhere:
#
#     Packaging/build-app.sh
set -euo pipefail
cd "${0:A:h}/.."

app="build/Gilbert.app"
certificate="Gilbert Local Signing"

echo "Building..."
swift build -c release --product Gilbert
products=$(swift build -c release --show-bin-path)

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$products/Gilbert" "$app/Contents/MacOS/"
cp -R "$products/Gilbert_Gilbert.bundle" "$app/Contents/Resources/"
cp Packaging/Info.plist "$app/Contents/"
plutil -replace CFBundleVersion -string "$(git rev-list --count HEAD)" "$app/Contents/Info.plist"

icons=$(mktemp -d)
trap 'rm -rf "$icons"' EXIT
swift Packaging/make-icon.swift Sources/Gilbert/Resources/img/cursor.png "$icons/Gilbert.iconset"
iconutil -c icns "$icons/Gilbert.iconset" -o "$app/Contents/Resources/Gilbert.icns"

# Signing must come last: any later change to the app breaks the signature.
Packaging/make-certificate.sh
echo "Signing. If macOS asks to use the key, choose Always Allow."
codesign --force --options runtime --sign "$certificate" "$app"
codesign --verify --strict "$app"

echo "Done: $PWD/$app"
echo "Quit Gilbert if it's running, then drag the app into Applications."
