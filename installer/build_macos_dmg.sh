#!/bin/zsh
# Builds the macOS release and packages it as C-BILLINGS.dmg.
# Run on macOS from any directory:
#   zsh installer/build_macos_dmg.sh

set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "C-BILLINGS.dmg can only be built on macOS." >&2
  exit 1
fi

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

export PATH="${HOME}/flutter/bin:/Users/rahulhajare/flutter/bin:${PATH}"

flutter pub get

# Xcode 27's lipo rejects Flutter's universal `lipo -verify_arch arm64 x86_64`.
# Build a single-architecture release for this Mac instead.
host_arch="$(uname -m)"
flutter build macos --release --config-only

derived="$root/build/macos"
xcodebuild \
  -workspace "$root/macos/Runner.xcworkspace" \
  -configuration Release \
  -scheme Runner \
  -derivedDataPath "$derived" \
  -destination "platform=macOS,arch=$host_arch" \
  "OBJROOT=$derived/Build/Intermediates.noindex" \
  "SYMROOT=$derived/Build/Products" \
  "ARCHS=$host_arch" \
  "ONLY_ACTIVE_ARCH=YES" \
  "EXCLUDED_ARCHS=$([[ "$host_arch" == "arm64" ]] && echo x86_64 || echo arm64)" \
  COMPILER_INDEX_STORE_ENABLE=NO

app="$root/build/macos/Build/Products/Release/C-BILLINGS.app"
if [[ ! -d "$app" ]]; then
  echo "Release build did not produce $app" >&2
  exit 1
fi

# Ad-hoc sign when no Developer ID certificate is installed. The app still
# installs by dragging to Applications; first launch may need right-click Open.
codesign --force --deep --sign - \
  --entitlements "$root/macos/Runner/Release.entitlements" \
  "$app"

out_dir="$root/build/macos/installer"
stage="$out_dir/stage"
dmg="$out_dir/C-BILLINGS.dmg"
rm -rf "$stage"
mkdir -p "$stage"
cp -R "$app" "$stage/C-BILLINGS.app"
ln -s /Applications "$stage/Applications"

rm -f "$dmg"
hdiutil create \
  -volname "C-BILLINGS" \
  -srcfolder "$stage" \
  -ov \
  -format UDZO \
  "$dmg"

rm -rf "$stage"
echo "Created $dmg"
