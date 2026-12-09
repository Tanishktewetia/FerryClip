#!/usr/bin/env bash
# Builds dist/FerryClip.app (ad-hoc signed, no Apple Developer ID needed) and dist/FerryClip-macOS.zip.
# Requirements: Xcode or the Command Line Tools (xcode-select --install). Run from anywhere: scripts/build-macos.sh
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PKG="$ROOT/macos"
DIST="$ROOT/dist"
APP="$DIST/FerryClip.app"
VERSION="$(sed -n 's:.*<Version>\(.*\)</Version>.*:\1:p' "$ROOT/windows/ClipSync.Windows/ClipSync.Windows.csproj" | head -1)"
VERSION="${VERSION:-1.1.1}"

# With only the Command Line Tools, the newest SDK's SwiftUI needs a macro plugin that is shipped with Xcode only.
# Prefer the newest SDK whose SwiftUI still builds without it (26.x); Xcode users get the default SDK.
if [[ -z "${SDKROOT:-}" && "$(xcode-select -p)" == *CommandLineTools* ]]; then
  for sdk in $(ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX26*.sdk 2>/dev/null | sort -rV); do export SDKROOT="$sdk"; break; done
fi
echo "==> Building FerryClip $VERSION ${SDKROOT:+(SDK: $(basename "$SDKROOT"))}"

cd "$PKG"
ARCHS=(--arch arm64 --arch x86_64)
if ! swift build -c release --product FerryClip "${ARCHS[@]}" 2>/dev/null; then
  echo "   (universal build unavailable here; building for $(uname -m) only)"
  ARCHS=()
  swift build -c release --product FerryClip
fi
BIN="$(swift build -c release --product FerryClip ${ARCHS[@]+"${ARCHS[@]}"} --show-bin-path)/FerryClip"

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/FerryClip"
cp "$ROOT/windows/ClipSync.Windows/Assets/ferryclip_logo.png" "$APP/Contents/Resources/ferryclip_logo.png"
cp "$ROOT/LICENSE" "$APP/Contents/Resources/LICENSE.txt"

ICONSET="$(mktemp -d)/AppIcon.iconset"; mkdir -p "$ICONSET"
swift "$PKG/scripts/make-icon.swift" "$ROOT/branding/FerryClip-logo.png" "$ICONSET/icon_512x512@2x.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$ICONSET/icon_512x512@2x.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>app.ferryclip.mac</string>
  <key>CFBundleName</key><string>FerryClip</string>
  <key>CFBundleDisplayName</key><string>FerryClip</string>
  <key>CFBundleExecutable</key><string>FerryClip</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>LSUIElement</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Copyright (c) 2026 Tanishk Tewetia. MIT License.</string>
  <key>NSLocalNetworkUsageDescription</key><string>FerryClip syncs clipboard text directly with your paired Android phone over your local network.</string>
  <key>NSBonjourServices</key><array><string>_clipsync._tcp</string></array>
</dict>
</plist>
PLIST

echo "==> Ad-hoc signing"
codesign --force --sign - --timestamp=none "$APP"
codesign --verify --strict "$APP"

rm -f "$DIST/FerryClip-macOS.zip"
ditto -c -k --keepParent "$APP" "$DIST/FerryClip-macOS.zip"
echo "==> Done: $APP"
echo "    Zip:  $DIST/FerryClip-macOS.zip"
