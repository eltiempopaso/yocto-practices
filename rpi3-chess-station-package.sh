#!/usr/bin/env bash
set -Eeuo pipefail

# --------------------------------------------------
# Configuration
# --------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$SCRIPT_DIR"

BUILD_DIR="$PROJECT_DIR/build-rpi3"
MACHINE="raspberrypi3-64"
IMAGE_NAME="chess-station-image"
PRODUCT="chess-station"

DEPLOY_DIR="$BUILD_DIR/tmp/deploy/images/$MACHINE"
OUTPUT_DIR="$PROJECT_DIR/deploy/updates"

ROOTFS="$DEPLOY_DIR/${IMAGE_NAME}-${MACHINE}.rootfs.tar.bz2"

VERSION_FILE="$PROJECT_DIR/conf/os-version"

# --------------------------------------------------
# Helpers
# --------------------------------------------------

error() {
    echo "ERROR: $*" >&2
    exit 1
}

# --------------------------------------------------
# Version
# --------------------------------------------------

[[ -f "$VERSION_FILE" ]] || error "Version file not found: $VERSION_FILE"

VERSION=$(tr -d '[:space:]' < "$VERSION_FILE")

if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    error "Invalid version in $VERSION_FILE. Expected X.Y.Z"
fi

# --------------------------------------------------
# Dependencies
# --------------------------------------------------

for cmd in gzip bzip2 tar sha256sum stat mktemp; do
    command -v "$cmd" >/dev/null 2>&1 ||
        error "Missing dependency: $cmd"
done

# --------------------------------------------------
# Locate rootfs
# --------------------------------------------------

[[ -f "$ROOTFS" ]] ||
    error "Rootfs archive not found: $ROOTFS"

echo "Firmware source: $ROOTFS"
echo "Firmware version: $VERSION"

# --------------------------------------------------
# Validate Yocto archive
# --------------------------------------------------

echo "Checking rootfs archive..."

bzip2 -t "$ROOTFS" ||
    error "Invalid rootfs bzip2 archive"

tar -tjf "$ROOTFS" >/dev/null ||
    error "Invalid rootfs tar archive"

# --------------------------------------------------
# Prepare package
# --------------------------------------------------

mkdir -p "$OUTPUT_DIR"

TMP_DIR="$(mktemp -d)"
PACKAGE_TMP=""

cleanup() {
    rm -rf "$TMP_DIR"

    if [[ -n "$PACKAGE_TMP" ]]; then
        rm -f "$PACKAGE_TMP"
    fi
}

trap cleanup EXIT

PACKAGE_NAME="$PRODUCT-update-$VERSION"
PACKAGE_DIR="$TMP_DIR/$PACKAGE_NAME"

mkdir -p "$PACKAGE_DIR"

# --------------------------------------------------
# Copy rootfs archive
# --------------------------------------------------

echo "Copying rootfs archive..."

cp "$ROOTFS" "$PACKAGE_DIR/rootfs.tar.bz2"

ROOTFS_SIZE=$(stat -c '%s' "$PACKAGE_DIR/rootfs.tar.bz2")

# --------------------------------------------------
# Generate manifest
# --------------------------------------------------

cat > "$PACKAGE_DIR/manifest.json" <<EOF
{
  "product": "$PRODUCT",
  "version": "$VERSION",
  "machine": "$MACHINE",
  "type": "rootfs",
  "format": "tar.bz2",
  "filesystem": "ext4",
  "filename": "rootfs.tar.bz2",
  "compressed_size": $ROOTFS_SIZE
}
EOF

# --------------------------------------------------
# Generate checksum
# --------------------------------------------------

echo "Generating SHA256..."

cd "$PACKAGE_DIR"

sha256sum rootfs.tar.bz2 > sha256sums

# --------------------------------------------------
# Create final package
# --------------------------------------------------

PACKAGE="$OUTPUT_DIR/$PACKAGE_NAME.tar.gz"

echo "Creating update package..."

PACKAGE_TMP=$(mktemp "$OUTPUT_DIR/.update.XXXXXX")

tar \
    --sort=name \
    --mtime='@0' \
    --owner=0 \
    --group=0 \
    --numeric-owner \
    -cf - \
    -C "$TMP_DIR" "$PACKAGE_NAME" \
    | gzip -n > "$PACKAGE_TMP"

mv -f "$PACKAGE_TMP" "$PACKAGE"
PACKAGE_TMP=""

# --------------------------------------------------
# Summary
# --------------------------------------------------

PACKAGE_SIZE=$(stat -c '%s' "$PACKAGE")

echo
echo "=========================================="
echo " Firmware package created successfully!"
echo "=========================================="
echo
echo "Package:          $PACKAGE"
echo "Version:          $VERSION"
echo "Machine:          $MACHINE"
echo "Rootfs size:      $ROOTFS_SIZE bytes"
echo "Package size:     $PACKAGE_SIZE bytes"
echo
