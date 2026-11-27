#!/bin/bash
# ClaudeBar installer.
#   curl -fsSL https://raw.githubusercontent.com/gemaantikahr/claudebar/main/install.sh | bash
# Downloads the latest release into ~/Applications, starts it, and turns on Open at Login.
# Uninstall: curl -fsSL https://raw.githubusercontent.com/gemaantikahr/claudebar/main/install.sh | bash -s -- --uninstall
set -euo pipefail

REPO="gemaantikahr/claudebar"
DEST="$HOME/Applications/ClaudeBar.app"
BIN="$DEST/Contents/MacOS/ClaudeBar"

if [[ "${1:-}" == "--uninstall" ]]; then
    [[ -x "$BIN" ]] && "$BIN" --login off >/dev/null 2>&1 || true
    pkill -x ClaudeBar 2>/dev/null || true
    rm -rf "$DEST"
    defaults delete io.github.gemaantikahr.claudebar >/dev/null 2>&1 || true
    echo "ClaudeBar removed."
    exit 0
fi

[[ "$(uname -s)" == "Darwin" ]] || { echo "ClaudeBar only runs on macOS."; exit 1; }
major=$(sw_vers -productVersion | cut -d. -f1)
(( major >= 13 )) || { echo "ClaudeBar needs macOS 13 (Ventura) or later."; exit 1; }
[[ -d /Applications/Claude.app ]] || echo "Note: the Claude desktop app was not found in /Applications. ClaudeBar opens sessions in it."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

echo "Downloading ClaudeBar..."
curl -fsSL "https://github.com/$REPO/releases/latest/download/ClaudeBar.zip" -o "$tmp/ClaudeBar.zip"
ditto -x -k "$tmp/ClaudeBar.zip" "$tmp"

pkill -x ClaudeBar 2>/dev/null || true
mkdir -p "$HOME/Applications"
rm -rf "$DEST"
mv "$tmp/ClaudeBar.app" "$DEST"
# The app is ad-hoc signed, not notarized; clear the quarantine flag if anything set it.
xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true

"$BIN" --login on || true
open "$DEST"

echo
echo "ClaudeBar is installed in ~/Applications and running."
echo "Tap the orange ✦ button in your Touch Bar's Control Strip to see your projects."
echo "(Right after install it can take up to ~30 seconds for the button to appear.)"
