#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="$ROOT_DIR/build"
mkdir -p "$OUT_DIR"

SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "SDK: $SDK"
xcrun --sdk iphoneos --show-sdk-version
xcrun swiftc --version

# 1. Eager slot @rpath/MOD.dylib: pure C shim, no Swift/UIKit dependencies.
xcrun --sdk iphoneos clang \
  -target arm64-apple-ios17.0 \
  -isysroot "$SDK" \
  -dynamiclib -O2 \
  -install_name @rpath/MOD.dylib \
  -o "$OUT_DIR/MOD.dylib" \
  "$ROOT_DIR/tweak/MODShim.c"

# 2. SwiftUI tweak dylib (loaded lazily by the C shim).
xcrun --sdk iphoneos swiftc \
  -target arm64-apple-ios17.0 \
  -sdk "$SDK" \
  -swift-version 5 \
  -parse-as-library \
  -emit-library \
  -module-name GTubeTweak \
  -O \
  -Xlinker -install_name -Xlinker @rpath/GTubeTweak.dylib \
  -Xlinker -rpath -Xlinker @executable_path/Frameworks \
  -framework SwiftUI -framework UIKit -framework Foundation \
  "$ROOT_DIR/tweak/GTubeSettings.swift" \
  "$ROOT_DIR/tweak/GTubeViews.swift" \
  "$ROOT_DIR/tweak/GTubeRuntime.swift" \
  -o "$OUT_DIR/GTubeTweak.dylib"

# The base app ships libswiftCompatibilitySpan.dylib in Frameworks. If the
# fresh dylib references an absolute /usr/lib/swift path for that library,
# rewrite it to the @rpath copy bundled with the app.
while IFS= read -r dep; do
  [ -z "$dep" ] && continue
  case "$dep" in
    *libswiftCompatibilitySpan.dylib)
      if [ "$dep" != "@rpath/libswiftCompatibilitySpan.dylib" ]; then
        install_name_tool -change "$dep" "@rpath/libswiftCompatibilitySpan.dylib" "$OUT_DIR/GTubeTweak.dylib" || true
      fi
      ;;
  esac
done < <(otool -L "$OUT_DIR/GTubeTweak.dylib" | tail -n +2 | awk '{print $1}')

echo "--- otool -L MOD.dylib (must be dependency-free) ---"
otool -L "$OUT_DIR/MOD.dylib"
echo "--- otool -L GTubeTweak.dylib ---"
otool -L "$OUT_DIR/GTubeTweak.dylib"
echo "--- Swift runtime dependencies ---"
otool -L "$OUT_DIR/GTubeTweak.dylib" | grep -i swift || true
echo "--- Undefined Swift symbols (sample) ---"
nm -u "$OUT_DIR/GTubeTweak.dylib" | grep -i '_swift' | head -25 || true
ls -lh "$OUT_DIR/MOD.dylib" "$OUT_DIR/GTubeTweak.dylib"
