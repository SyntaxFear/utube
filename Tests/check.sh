#!/bin/bash
# Checks that the app still understands YouTube's lists. Run it when a screen is suddenly empty.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$(mktemp -d); trap 'rm -rf "$out"' EXIT
swiftc -swift-version 5 -o "$out/live" App/Data/{Models,JSON,Reader,YouTube,YouTubeAccount}.swift Tests/live.swift
"$out/live"
