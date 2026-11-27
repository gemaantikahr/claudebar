#!/bin/bash
# Build ClaudeBar.app with swiftc (no Xcode needed, only the Command Line Tools).
#   ./build.sh          build build/ClaudeBar.app for this Mac
#   ./build.sh test     run the ProjectStore tests
#   ./build.sh install  build, copy to ~/Applications, and launch
#   ./build.sh release  build a universal (Apple Silicon + Intel) app and zip it to build/ClaudeBar.zip
set -euo pipefail
cd "$(dirname "$0")"

MODE="${1:-}"
MIN_MACOS=13.0
APP=build/ClaudeBar.app

if [[ "$MODE" == "test" ]]; then
    mkdir -p build
    swiftc -O Sources/ProjectStore.swift Tests/main.swift -o build/ProjectStoreTests
    ./build/ProjectStoreTests
    exit 0
fi

compile() { # $1 = arch, $2 = output
    swiftc -O -target "$1-apple-macos$MIN_MACOS" Sources/*.swift \
        -framework AppKit -framework ServiceManagement -o "$2"
}

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/Info.plist "$APP/Contents/Info.plist"

if [[ "$MODE" == "release" ]]; then
    compile arm64 build/ClaudeBar-arm64
    compile x86_64 build/ClaudeBar-x86_64
    lipo -create build/ClaudeBar-arm64 build/ClaudeBar-x86_64 -output "$APP/Contents/MacOS/ClaudeBar"
    rm build/ClaudeBar-arm64 build/ClaudeBar-x86_64
else
    compile "$(uname -m)" "$APP/Contents/MacOS/ClaudeBar"
fi
codesign --force --sign - "$APP"
echo "Built $APP"

if [[ "$MODE" == "release" ]]; then
    rm -f build/ClaudeBar.zip
    ditto -c -k --keepParent "$APP" build/ClaudeBar.zip
    echo "Packaged build/ClaudeBar.zip"
fi

if [[ "$MODE" == "install" ]]; then
    pkill -x ClaudeBar 2>/dev/null || true
    mkdir -p ~/Applications
    rm -rf ~/Applications/ClaudeBar.app
    cp -R "$APP" ~/Applications/ClaudeBar.app
    open ~/Applications/ClaudeBar.app
    echo "Installed and launched ~/Applications/ClaudeBar.app"
fi
