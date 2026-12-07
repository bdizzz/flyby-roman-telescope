#!/bin/sh
# Runs the tests. With only the Command Line Tools installed (no Xcode
# selected), SwiftPM can't find swift-testing on its own, so point it there.
set -e
cd "$(dirname "$0")/.."
dev=$(xcode-select -p 2>/dev/null || true)
case "$dev" in
  */CommandLineTools)
    D="$dev/Library/Developer"
    exec swift test -Xswiftc -F"$D/Frameworks" -Xlinker -F"$D/Frameworks" \
      -Xlinker -rpath -Xlinker "$D/Frameworks" -Xlinker -rpath -Xlinker "$D/usr/lib" "$@" ;;
  *) exec swift test "$@" ;;
esac
