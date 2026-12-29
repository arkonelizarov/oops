#!/bin/bash
# Draws docs/screenshot.png, docs/logo.png and docs/icon.png. Run build.sh first. Draws into memory: shows no window, takes no focus, changes no layout.
set -euo pipefail
cd "$(dirname "$0")/.."
products=build/xcode.noindex/Build/Products/Release
swiftc -swift-version 5 -parse-as-library -o build/tools/logo Sources/Oops/Logo.swift scripts/logosheet.swift &
logo=$!
swiftc -swift-version 5 -I "$products" -L "$products" -lOopsCore -o build/tools/screenshot \
	Sources/Oops/PanelView.swift Sources/Oops/FooterIcons.swift Sources/Oops/SearchField.swift Sources/Oops/AppList.swift scripts/screenshot/Model.swift scripts/screenshot/main.swift
wait $logo
build/tools/logo docs/logo.png
build/tools/screenshot docs/screenshot.png
build/tools/screenshot docs/list.png list
cp build/Oops.iconset/icon_128x128@2x.png docs/icon.png
