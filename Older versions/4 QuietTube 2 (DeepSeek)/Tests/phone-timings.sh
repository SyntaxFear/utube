#!/bin/bash
# Shows how fast videos started and how much sound was lost on the real iPhone. Numbers only.
set -euo pipefail
PHONE=${1:-$(xcrun devicectl list devices 2>/dev/null | grep physical | grep -oE '[0-9A-F]{8}-[0-9A-F]{16}' | head -1)}
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
xcrun devicectl device copy from --device "$PHONE" --domain-type appDataContainer --domain-identifier com.parastashvili.quiettube2 \
  --source Library/Caches/timings.txt --destination "$out/timings.txt" > /dev/null
tail -${2:-60} "$out/timings.txt"
