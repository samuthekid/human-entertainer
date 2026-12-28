#!/bin/bash
# ./build.sh            cria "build/Human Entertainer.app", assinada só para este Mac
# ./build.sh --release  cria também "build/HumanEntertainer.zip", para publicar: Apple silicon e Intel, com Developer ID e notarizada.
#                       Usa o acesso à Apple guardado no Keychain (xcrun notarytool store-credentials).
set -euo pipefail
cd "$(dirname "$0")"
release=${1:-}
[ "$release" = --release ] && archs="--arch arm64 --arch x86_64" || archs=""
swift build -c release $archs
app="build/Human Entertainer.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release $archs --show-bin-path)/HumanEntertainer" "$app/Contents/MacOS/"
mkdir "$app/Contents/Resources"
cp -R Fonts "$app/Contents/Resources/"
cp Icon/AppIcon.icns "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>ATSApplicationFontsPath</key><string>Fonts</string>
	<key>CFBundleExecutable</key><string>HumanEntertainer</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundleIdentifier</key><string>com.samuapps.humanentertainer</string>
	<key>CFBundleName</key><string>Human Entertainer</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>1.0</string>
	<key>CFBundleVersion</key><string>1</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>LSUIElement</key><true/>
	<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
	<key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
if [ "$release" != --release ]; then
	codesign --force --sign - "$app"
	echo "$PWD/$app"
	exit
fi
zip=build/HumanEntertainer.zip
rm -f "$zip"
codesign --force --options runtime --timestamp --sign "Developer ID Application" "$app"
codesign --verify --strict "$app"
ditto -c -k --keepParent "$app" build/upload.zip
xcrun notarytool submit build/upload.zip --keychain-profile "${NOTARY_PROFILE:-shanshui}" --wait
rm build/upload.zip
xcrun stapler staple "$app"  # falha se a Apple não aceitou: nesse caso não há zip
spctl -a -vv -t exec "$app" 2>&1 | grep -v origin=
ditto -c -k --keepParent "$app" "$zip"
echo "$PWD/$zip"
