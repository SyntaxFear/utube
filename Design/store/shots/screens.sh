#!/bin/bash
# screens.sh <iPhone 17 Pro Max simulator> [tests]   Real screens of the app with invented videos, into ../screens (1320 × 2868).
set -euo pipefail
cd "$(dirname "$0")/../../.."
id=$1; shift
node Design/store/shots/demo.cjs "$PWD/build/demo"
xcrun simctl bootstatus "$id" -b > /dev/null
xcrun simctl status_bar "$id" override --time 09:41 --batteryState charged --batteryLevel 100 --cellularMode active --cellularBars 4 --wifiBars 3
[ $# -gt 0 ] || set -- Pictures
TEST_RUNNER_DEMO="$PWD/build/demo" Tests/screens.sh "$id" Design/store/screens "$@"
