#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Darwin ]]; then
  echo "A Mac with Xcode Command Line Tools is required to build the app."
  exit 1
fi
arch_name="${1:-$(uname -m)}"
case "$arch_name" in arm64|x86_64) ;; *) echo "Use arm64 or x86_64"; exit 1 ;; esac
export MACOSX_DEPLOYMENT_TARGET=13.0
swift test --filter PDFRelayCoreTests
swift build -c release --arch "$arch_name"
binary_dir="$(swift build -c release --arch "$arch_name" --show-bin-path)"
bundle="dist/$arch_name/PDF Relay.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
cp "$binary_dir/PDFRelay" "$bundle/Contents/MacOS/PDFRelay"
cp scripts/Info.plist "$bundle/Contents/Info.plist"
if [[ -f scripts/AppIcon.icns ]]; then cp scripts/AppIcon.icns "$bundle/Contents/Resources/AppIcon.icns"; fi
printf 'APPL????' > "$bundle/Contents/PkgInfo"
codesign --force --deep --sign - "$bundle"
codesign --verify --deep --strict "$bundle"
ditto -c -k --sequesterRsrc --keepParent "$bundle" "dist/PDF-Relay-$arch_name.zip"
staging="$(mktemp -d "${TMPDIR:-/tmp}/pdf-relay-dmg.XXXXXX")"
trap 'rmdir "$staging" 2>/dev/null || true' EXIT
ditto "$bundle" "$staging/PDF Relay.app"
ln -s /Applications "$staging/Applications"
hdiutil create -volname "PDF Relay" -srcfolder "$staging" -format UDZO -ov "dist/PDF-Relay-$arch_name.dmg"
hdiutil verify "dist/PDF-Relay-$arch_name.dmg"
# Only generated staging contents are removed; the app and installers remain in dist.
find "$staging" -depth -delete
trap - EXIT
echo "Built $bundle"
echo "This local build is ad-hoc signed, not notarized for public distribution."
