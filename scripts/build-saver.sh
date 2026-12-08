#!/bin/sh
# Builds "Flyby Roman Telescope.saver" in build/, without Xcode: SwiftPM
# builds the screensaver as a dynamic library, and this wraps it in a bundle
# and signs it ad hoc (so it runs on this Mac only, until there's a Developer ID).
#
#   scripts/build-saver.sh            build it
#   scripts/build-saver.sh --install  and copy it to ~/Library/Screen Savers
set -eu
cd "$(dirname "$0")/.."
swift build -c release --product FlybySaver
bin=$(swift build -c release --show-bin-path)
saver="build/Flyby Roman Telescope.saver"
rm -rf "$saver"
mkdir -p "$saver/Contents/MacOS"
cp Resources/Info.plist "$saver/Contents/Info.plist"
cp "$bin/libFlybySaver.dylib" "$saver/Contents/MacOS/FlybySaver"
codesign --force --sign - "$saver"
echo "Built $saver"
if [ "${1:-}" = "--install" ]; then
  dest="$HOME/Library/Screen Savers"
  mkdir -p "$dest"
  rm -rf "$dest/Flyby Roman Telescope.saver"
  cp -R "$saver" "$dest/"
  # The host keeps the old code loaded until it quits.
  killall legacyScreenSaver 2>/dev/null || true
  echo "Installed in $dest: pick it in System Settings → Screen Saver"
fi
