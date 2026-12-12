#!/bin/sh
set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
fixture_dir=$(mktemp -d "${TMPDIR:-/tmp}/snoozy-notch-panel.XXXXXX")
trap 'rm -rf "$fixture_dir"' EXIT HUP INT TERM

xcrun swiftc -swift-version 6 -parse-as-library \
    "$repo_root/Sources/LetItBrewApp/PanelHostedContent.swift" \
    "$repo_root/scripts/tests/fixtures/NotchPanelHostingTests.swift" \
    -o "$fixture_dir/notch-panel-hosting-tests"
"$fixture_dir/notch-panel-hosting-tests"
