#!/bin/bash
# Builds QuietTube 2 and installs it on the iPhone paired with this Mac.
set -euo pipefail
cd "$(dirname "$0")"
PHONE=${1:-$(xcrun devicectl list devices 2>/dev/null | grep physical | grep -oE '[0-9A-F]{8}-[0-9A-F]{16}' | head -1)}
[ -n "$PHONE" ] || { echo "No iPhone found. Unlock it, and connect it by cable or the same Wi-Fi."; exit 1; }
node --test Tests/*.mjs > /dev/null || { echo "Tests failed, nothing installed. See: node --test Tests/*.mjs"; exit 1; }
echo "Building..."
xcodebuild -project QuietTube2.xcodeproj -scheme QuietTube2 -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build -allowProvisioningUpdates -quiet build
echo "Installing on $PHONE..."
xcrun devicectl device install app --device "$PHONE" build/Build/Products/Release-iphoneos/QuietTube2.app > /dev/null
echo "Done."
