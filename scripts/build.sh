#!/bin/bash
# Builds Oops with Xcode. Needs XcodeGen and Config/Local.xcconfig with your developer team.
# Usage: build.sh [--install] [--unsigned] | build.sh --test | build.sh --release [BUILD_SETTING=VALUE ...]
# --release signs with Developer ID, has Apple notarize the app and writes build/Oops.dmg
# for people and build/Oops.zip for updates, both with the same app. What is needed to read crash reports goes to symbols.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/Oops.iconset build/tools
# macOS may know only the Oops in Applications. At login it could otherwise open one of these copies instead.
forget_copies() {
	local lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
	find "$PWD/build" -name Oops.app -prune -exec "$lsregister" -u {} \; >/dev/null 2>&1 || true
}
trap forget_copies EXIT

# Without them nobody can read a crash report of this build. They lie outside build, which people empty.
keep_symbols() {
	uuids() { dwarfdump --uuid "$1" | awk '{ print $2, $3 }'; }
	mkdir -p "$1"
	ditto build/release.noindex/Oops.xcarchive/dSYMs "$1"
	[[ $(uuids "$1/Oops.app.dSYM") == "$(uuids build/release.noindex/app/Oops.app/Contents/MacOS/Oops)" ]] ||
		{ echo "The symbols in $1 do not belong to this app." >&2; exit 1; }
	echo "Symbols: $1"
}

swiftc -swift-version 6 -parse-as-library -o build/tools/icon Sources/Oops/Logo.swift scripts/icon.swift
build/tools/icon build/Oops.iconset
iconutil -c icns build/Oops.iconset -o build/Oops.icns
xcodegen generate --quiet

if [[ ${1:-} == --test ]]; then
	xcodebuild test -quiet -project Oops.xcodeproj -scheme Tests -destination "platform=macOS,arch=arm64" -derivedDataPath build/xcode.noindex
	exec scripts/test-mcp-process.sh
fi

if [[ ${1:-} == --release ]]; then
	[[ -z $(git status --porcelain) ]] || { echo "Commit your changes first: a release is built from a commit." >&2; exit 1; }
	build_number() { sed -n 's/^ *CURRENT_PROJECT_VERSION: *"\([0-9]*\)".*/\1/p'; }
	# The build number counts releases: one more than the releases before it, each of which has a tag.
	number=$(build_number <project.yml)
	releases=$(git tag --list 'v*' | wc -l | tr -d ' ')
	[[ $number == $((releases + 1)) ]] ||
		{ echo "Set CURRENT_PROJECT_VERSION in project.yml to $((releases + 1)): this is release $((releases + 1))." >&2; exit 1; }
	archive=build/release.noindex/Oops.xcarchive
	rm -rf build/release.noindex build/Oops.zip build/Oops.dmg
	mkdir -p build/release.noindex
	xcodebuild archive -quiet -project Oops.xcodeproj -scheme Oops -configuration Release \
		-destination "generic/platform=macOS" -derivedDataPath build/xcode.noindex -archivePath "$archive" \
		-allowProvisioningUpdates "${@:2}"
	for key in OopsTeam OopsUpdateRepository; do
		[[ -n $(/usr/libexec/PlistBuddy -c "Print :$key" "$archive/Products/Applications/Oops.app/Contents/Info.plist") ]] ||
			{ echo "$key is empty, so this build could never update itself." >&2; exit 1; }
	done
	xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist Config/Export/ExportOptions.plist \
		-exportPath build/release.noindex/upload -allowProvisioningUpdates
	echo "Uploaded. Waiting for Apple's check…"
	for _ in $(seq 1 60); do
		if xcodebuild -exportNotarizedApp -archivePath "$archive" -exportPath build/release.noindex/app >/dev/null 2>&1; then
			# Without ._ files, which break the signature when the archive is opened with unzip.
			ditto -c -k --norsrc --keepParent build/release.noindex/app/Oops.app build/Oops.zip
			unzip -q build/Oops.zip -d build/release.noindex/unzipped
			codesign --verify --deep --strict build/release.noindex/unzipped/Oops.app ||
				{ rm build/Oops.zip; echo "The signature does not survive unzip." >&2; exit 1; }
			echo "Ready: build/Oops.zip"
			# The image itself is not signed: that needs a Developer ID certificate on this Mac. The app inside is.
			scripts/dmg/dmg.sh build/release.noindex/app/Oops.app build/Oops.dmg
			version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" build/release.noindex/app/Oops.app/Contents/Info.plist)
			keep_symbols "symbols/$version-$number-$(git rev-parse --short HEAD)"
			exit 0
		fi
		sleep 20
	done
	echo "Apple has not approved the app yet. See Xcode → Window → Organizer." >&2
	exit 1
fi

signing=()
[[ " $* " != *" --unsigned "* ]] || signing=(CODE_SIGNING_ALLOWED=NO)
xcodebuild build -quiet -project Oops.xcodeproj -scheme Oops -configuration Release \
	-destination "platform=macOS,arch=arm64" -derivedDataPath build/xcode.noindex ${signing[@]+"${signing[@]}"}
app=build/xcode.noindex/Build/Products/Release/Oops.app
echo "Built: $app"

if [[ " $* " == *" --install "* ]]; then
	ditto "$app" /Applications/Oops.app
	echo "Installed: /Applications/Oops.app"
fi
