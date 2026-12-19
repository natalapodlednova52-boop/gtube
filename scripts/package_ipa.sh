#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_PATH="$ROOT_DIR/ios/build/Build/Products/Release-iphoneos/gtube.app"
DIST_DIR="$ROOT_DIR/dist"
PAYLOAD_DIR="$DIST_DIR/Payload"
IPA_NAME="gtube-unsigned.ipa"
IPA_PATH="$DIST_DIR/$IPA_NAME"

if [ ! -d "$APP_PATH" ]; then
  echo "ERROR: app bundle not found: $APP_PATH" >&2
  exit 1
fi

echo "App bundle: $APP_PATH"
rm -rf "$DIST_DIR"
mkdir -p "$PAYLOAD_DIR"

if command -v ditto >/dev/null 2>&1; then
  ditto --norsrc --noextattr "$APP_PATH" "$PAYLOAD_DIR/gtube.app"
else
  cp -R "$APP_PATH" "$PAYLOAD_DIR/gtube.app"
fi

find "$DIST_DIR" -name '.DS_Store' -type f -delete

rm -f "$IPA_PATH"
(
  cd "$DIST_DIR"
  zip -qry "$IPA_NAME" Payload
)

LISTING="$(unzip -l "$IPA_PATH")"

check_entry() {
  local pattern="$1"
  local label="$2"
  if ! printf '%s\n' "$LISTING" | grep -Eq "$pattern"; then
    echo "ERROR: missing $label in $IPA_NAME" >&2
    printf '%s\n' "$LISTING" >&2
    exit 1
  fi
  echo "OK: $label"
}

check_entry 'Payload/gtube\.app/gtube$' 'Payload/gtube.app/gtube'
check_entry 'Payload/gtube\.app/Info\.plist$' 'Payload/gtube.app/Info.plist'

echo ""
echo "IPA: $IPA_PATH"
ls -lh "$IPA_PATH"

echo ""
echo "Top-level entries:"
unzip -Z1 "$IPA_PATH" | awk -F/ '{print $1}' | sort -u

echo ""
echo "Payload contents:"
printf '%s\n' "$LISTING"
