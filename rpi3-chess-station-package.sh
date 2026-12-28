
#!/usr/bin/env bash
set -euo pipefail

# --------------------------------------------------
# Configuration
# --------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR" && pwd)"

BUILD_DIR="$PROJECT_DIR/build-rpi3"
MACHINE="raspberrypi3-64"
IMAGE_NAME="chess-station-image"
PRODUCT="chess-station"

DEPLOY_DIR="$BUILD_DIR/tmp/deploy/images/$MACHINE"
OUTPUT_DIR="$PROJECT_DIR/deploy/updates"

ROOTFS="$DEPLOY_DIR/${IMAGE_NAME}-${MACHINE}.rootfs.ext3"

# --------------------------------------------------
# Version argument
# --------------------------------------------------

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <version>"
    echo "Example: $0 0.2.0"
    exit 1
fi

VERSION="$1"

if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "ERROR: Invalid version. Expected format: X.Y.Z"
    exit 1
fi

# --------------------------------------------------
# Dependencies
# --------------------------------------------------

for cmd in gzip tar sha256sum stat mktemp; do
    command -v "$cmd" >/dev/null || {
        echo "ERROR: Missing dependency: $cmd"
        exit 1
    }
done

# --------------------------------------------------
# Locate rootfs
# --------------------------------------------------

if [[ ! -f "$ROOTFS" ]]; then
    echo "ERROR: Rootfs image not found:"
    echo "  $ROOTFS"
    exit 1
fi

echo "Firmware source: $ROOTFS"
echo "Firmware version: $VERSION"

# --------------------------------------------------
# Prepare package
# --------------------------------------------------

mkdir -p "$OUTPUT_DIR"

TMP_DIR="$(mktemp -d)"
PACKAGE_TMP=""

cleanup() {
    rm -rf "$TMP_DIR"
    [[ -z "$PACKAGE_TMP" ]] || rm -f "$PACKAGE_TMP"
}
trap cleanup EXIT

PACKAGE_DIR="$TMP_DIR/$PRODUCT-update-$VERSION"
mkdir -p "$PACKAGE_DIR"

# --------------------------------------------------
# Compress rootfs
# --------------------------------------------------

echo "Compressing rootfs..."

gzip -9 -n -c "$ROOTFS" > "$PACKAGE_DIR/rootfs.ext4.gz"

RAW_SIZE=$(stat -c '%s' "$ROOTFS")
COMPRESSED_SIZE=$(stat -c '%s' "$PACKAGE_DIR/rootfs.ext4.gz")

# --------------------------------------------------
# Generate manifest
# --------------------------------------------------

cat > "$PACKAGE_DIR/manifest.json" <<EOF
{
  "product": "$PRODUCT",
  "version": "$VERSION",
  "machine": "$MACHINE",
  "type": "rootfs",
  "format": "ext4",
  "filename": "rootfs.ext4.gz",
  "raw_size": $RAW_SIZE,
  "compressed_size": $COMPRESSED_SIZE
}
EOF

# --------------------------------------------------
# Generate checksum
# --------------------------------------------------

cd "$PACKAGE_DIR"
sha256sum rootfs.ext4.gz > sha256sums

# --------------------------------------------------
# Create final archive
# --------------------------------------------------

PACKAGE="$OUTPUT_DIR/$PRODUCT-update-$VERSION.tar.gz"

echo "Creating update package..."

PACKAGE_TMP=$(mktemp "$OUTPUT_DIR/.update.XXXXXX")

tar --sort=name \
    --mtime='@0' \
    --owner=0 \
    --group=0 \
    --numeric-owner \
    -cf - -C "$TMP_DIR" "$PRODUCT-update-$VERSION" \
    | gzip -n > "$PACKAGE_TMP"

mv -f "$PACKAGE_TMP" "$PACKAGE"
PACKAGE_TMP=""

# --------------------------------------------------
# Summary
# --------------------------------------------------

echo
echo "Firmware package created successfully!"
echo
echo "Package: $PACKAGE"
echo "Version: $VERSION"
echo "Machine: $MACHINE"
echo "Raw size:        $RAW_SIZE bytes"
echo "Compressed size: $COMPRESSED_SIZE bytes"
echo "Package size:    $(stat -c '%s' "$PACKAGE") bytes"
