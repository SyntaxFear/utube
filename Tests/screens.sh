#!/bin/bash
# Walks through the app in a simulator and saves a picture of every case. Muted, and never with a real account.
# Tests/screens.sh <simulator id> <folder for the pictures> [tests, such as BlockingScreens/testBlockAndUndo]
set -euo pipefail
cd "$(dirname "$0")/.."
id=$1; mkdir -p "$2"; export TEST_RUNNER_SHOTS="$(cd "$2" && pwd)"; shift 2
xcodegen generate > /dev/null
xcrun simctl bootstatus "$id" -b > /dev/null
walk() {
  xcodebuild test -project UTube.xcodeproj -scheme Screens -destination "id=$id" -parallel-testing-enabled NO -collect-test-diagnostics never "$@" 2>&1 \
    | grep --line-buffered -E "Test Case.*(passed|failed)|error:|\*\* TEST" || true
}
if [ $# -gt 0 ]; then walk "${@/#/-only-testing:UTubeScreens/}"; else walk -skip-testing:UTubeScreens/LookScreens/testDark; fi
if [ $# -eq 0 ] || [[ " $* " == *testDark* ]]; then
  xcrun simctl ui "$id" appearance dark
  walk -only-testing:UTubeScreens/LookScreens/testDark
  xcrun simctl ui "$id" appearance light
fi
