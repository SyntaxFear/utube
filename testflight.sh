#!/bin/bash
# Sends a new build to TestFlight, for internal testing only. First raise CURRENT_PROJECT_VERSION in project.yml.
# `./testflight.sh store` sends one that can also be put on the App Store page. It submits nothing.
set -euo pipefail
cd "$(dirname "$0")"
OPTIONS=testflight.plist; [ "${1:-}" = store ] && OPTIONS=store.plist
xcodegen generate
node --test Tests/*.mjs > /dev/null || { echo "Tests failed, nothing sent."; exit 1; }
rm -rf build/UTube.xcarchive
xcodebuild archive -project UTube.xcodeproj -scheme UTube -configuration Release -destination 'generic/platform=iOS' \
  -archivePath build/UTube.xcarchive -derivedDataPath build -allowProvisioningUpdates -quiet
xcodebuild -exportArchive -archivePath build/UTube.xcarchive -exportPath build/upload -exportOptionsPlist "$OPTIONS" -allowProvisioningUpdates
echo "Sent. It shows up in TestFlight after a few minutes."
