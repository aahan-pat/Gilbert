#!/bin/zsh
# Builds build/Gilbert.app, using the files in Packaging:
#
#     ./build-app.sh          # just the steps
#     ./build-app.sh --v      # explains each step and shows all output
set -euo pipefail

verbose=false
for option in "$@"; do
    case "$option" in
        --v | -v | --verbose) verbose=true ;;
        *)
            echo "Usage: build-app.sh [--v]" >&2
            exit 2
            ;;
    esac
done

cd "${0:A:h}"
app="build/Gilbert.app"
certificate="Gilbert Local Signing"
version=$(plutil -extract CFBundleShortVersionString raw Packaging/Info.plist)
build=$(git rev-list --count HEAD)
temporary=$(mktemp -d)

current="Starting"
step() {
    current="$2"
    if $verbose; then print; fi
    print -P "%B[$1/6] $2%b"
}
# Only shown with --v.
explain() { if $verbose; then print -r -- "      $1"; fi }
# Runs a command. Without --v, its output is only shown if it fails.
run() {
    # "exit" rather than "return", so that finish always runs.
    if $verbose; then "$@" || exit 1; return; fi
    "$@" > "$temporary/output" 2>&1 || { cat "$temporary/output" >&2; exit 1; }
}
finished=false
finish() {
    rm -rf "$temporary"
    if ! $finished; then
        print -P "\n%F{red}%BStopped at: $current.%b%f The reason should be just above." >&2
    fi
}
trap finish EXIT

mode=""
if $verbose; then mode=" %F{cyan}[verbose mode]%f"; fi
print -P "%BBuilding Gilbert $version (build $build)%b$mode"

step 1 "Compiling the code"
explain "Turning the Swift code into a program that's optimized for everyday use."
explain "This is the slowest step. \"search path not found\" warnings are harmless."
run swift build -c release --product Gilbert
products=$(swift build -c release --show-bin-path)

step 2 "Putting the app together"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
explain "Adding the program"
cp "$products/Gilbert" "$app/Contents/MacOS/"
explain "Adding the images and fonts"
cp -R "$products/Gilbert_Gilbert.bundle" "$app/Contents/Resources/"
explain "Adding Info.plist, with version $version and build $build"
cp Packaging/Info.plist "$app/Contents/"
plutil -replace CFBundleVersion -string "$build" "$app/Contents/Info.plist"

step 3 "Drawing the icon"
cat="Sources/Gilbert/Resources/img/cursor.png"
explain "Drawing $cat in 10 sizes"
run swift Packaging/make-icon.swift "$cat" "$temporary/Gilbert.iconset"
explain "Combining them into Gilbert.icns"
run iconutil -c icns "$temporary/Gilbert.iconset" -o "$app/Contents/Resources/Gilbert.icns"

step 4 "Getting the signing certificate"
explain "It lets macOS recognize every build as the same app, so permissions are kept."
run Packaging/make-certificate.sh

# This must come after everything is added: any later change breaks the signature.
step 5 "Signing the app (if macOS asks to use the key, choose Always Allow)"
run codesign --force --options runtime --sign "$certificate" "$app"

step 6 "Checking the signature"
run codesign --verify --strict "$app"
explain "The app is complete and correctly signed."
finished=true

print -P "\n%F{green}%BDone in $SECONDS seconds:%b%f $app"
print "To install it, quit Gilbert, run \"open build\" and drag Gilbert into Applications."
