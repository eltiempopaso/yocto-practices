#!/usr/bin/env bash
# Install a Chess Station rootfs update into the inactive A/B slot.
# Uses BusyBox tar.

set -Eeuo pipefail

FIRMWARE_DIR="/data/.firmwares"
PRODUCT="chess-station"
MACHINE="raspberrypi3-64"

ROOTFS_A="/dev/mmcblk0p2"
ROOTFS_B="/dev/mmcblk0p3"
ROOTFS_SWITCH="/usr/bin/rootfs-switch"
MOUNT_BASE="/mnt"
VERSION_FILE="/etc/os-version"

log() { echo "[fw-upgrade] $*"; }
die() { echo "[fw-upgrade] ERROR: $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "Run as root"
[[ -x "$ROOTFS_SWITCH" ]] || die "rootfs-switch not found"
[[ -d "$FIRMWARE_DIR" ]] || die "Firmware directory not found"
[[ -f "$VERSION_FILE" ]] || die "Installed OS version not found"

for cmd in tar bzip2 sha256sum python3 awk readlink mount umount find rm mktemp sync tr; do
    command -v "$cmd" >/dev/null 2>&1 || die "Missing dependency: $cmd"
done

# Read installed version.
CURRENT_VERSION=$(tr -d '[:space:]' < "$VERSION_FILE")
[[ "$CURRENT_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
    die "Invalid installed OS version: $CURRENT_VERSION"

# Locate the only update package.
shopt -s nullglob
packages=("$FIRMWARE_DIR"/"$PRODUCT"-update-*.tar.gz)
[[ ${#packages[@]} -eq 1 ]] || die "Expected exactly one update package in $FIRMWARE_DIR"
PACKAGE="${packages[0]}"

TMP_DIR=$(mktemp -d)
MOUNT_POINT=""
MOUNTED=0

cleanup() {
    if [[ "$MOUNTED" -eq 1 ]]; then
        umount "$MOUNT_POINT" || log "WARNING: could not unmount $MOUNT_POINT"
    fi
    [[ -z "$MOUNT_POINT" ]] || rmdir "$MOUNT_POINT" 2>/dev/null || true
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

log "Package: $(basename "$PACKAGE")"

# Extract outer package.
tar -tzf "$PACKAGE" >/dev/null || die "Invalid update package"
tar -xzf "$PACKAGE" -C "$TMP_DIR" || die "Cannot extract update package"

MANIFEST=$(find "$TMP_DIR" -mindepth 2 -maxdepth 2 -name manifest.json -type f -print -quit)
[[ -n "$MANIFEST" ]] || die "manifest.json not found"

PACKAGE_DIR=${MANIFEST%/*}
ROOTFS_ARCHIVE="$PACKAGE_DIR/rootfs.tar.bz2"

[[ -f "$ROOTFS_ARCHIVE" && -f "$PACKAGE_DIR/sha256sums" ]] ||
    die "Incomplete update package"

# Read and validate manifest.
VERSION=$(python3 - "$MANIFEST" <<'PY'
import json, re, sys

with open(sys.argv[1]) as f:
    m = json.load(f)

expected = {
    "product": "chess-station",
    "machine": "raspberrypi3-64",
    "type": "rootfs",
    "format": "tar.bz2",
    "filesystem": "ext4",
    "filename": "rootfs.tar.bz2",
}

for k, v in expected.items():
    if m.get(k) != v:
        raise SystemExit("Invalid manifest field: " + k)

version = m.get("version", "")
if not isinstance(version, str) or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
    raise SystemExit("Invalid firmware version")

print(version)
PY
) || die "Invalid manifest"

[[ "$(basename "$PACKAGE")" == "$PRODUCT-update-$VERSION.tar.gz" ]] ||
    die "Package filename does not match manifest"

log "Package version: $VERSION"
log "Installed version: $CURRENT_VERSION"

# Verify package integrity.
log "Verifying package checksum..."
time (
    cd "$PACKAGE_DIR"
    sha256sum -c sha256sums
) || die "Rootfs checksum failed"

log "Package checksum verified."

#bzip2 -t "$ROOTFS_ARCHIVE" || die "Invalid rootfs archive"

# Skip if this version is already installed.
if [[ "$VERSION" == "$CURRENT_VERSION" ]]; then
    log "Version $VERSION is already installed. Nothing to do."
    exit 0
fi

# Identify the running A/B slot.
ROOT_DEV=$(awk '$5 == "/" { print $3; exit }' /proc/self/mountinfo)
[[ -n "$ROOT_DEV" ]] || die "Cannot determine current root device"

ROOT_SYS_PATH=$(readlink -f "/sys/dev/block/$ROOT_DEV") ||
    die "Cannot resolve root device"

ACTIVE_PART=$(basename "$ROOT_SYS_PATH")

case "$ACTIVE_PART" in
    "$(basename "$ROOTFS_A")")
        ACTIVE_SLOT="A"
        TARGET_SLOT="B"
        TARGET="$ROOTFS_B"
        ;;
    "$(basename "$ROOTFS_B")")
        ACTIVE_SLOT="B"
        TARGET_SLOT="A"
        TARGET="$ROOTFS_A"
        ;;
    *)
        die "Running rootfs is not an A/B partition: $ACTIVE_PART"
        ;;
esac

[[ -b "$TARGET" ]] || die "Target partition not found: $TARGET"

if awk -v dev="$TARGET" '$1 == dev { found=1 } END { exit !found }' /proc/mounts; then
    die "Target partition is mounted"
fi

echo
echo "Current version: $CURRENT_VERSION"
echo "New version:     $VERSION"
echo "Active slot:     $ACTIVE_SLOT"
echo "Target slot:     $TARGET_SLOT ($TARGET)"
echo "Filesystem UUID will be preserved."
echo

#read -r -p "Continue? [y/N] " answer
#[[ "$answer" =~ ^[Yy]$ ]] || die "Upgrade cancelled"

MOUNT_POINT=$(mktemp -d "$MOUNT_BASE/chess-rootfs.XXXXXX")

log "Mounting $TARGET..."
mount -t ext4 "$TARGET" "$MOUNT_POINT" || die "Cannot mount target partition"
MOUNTED=1

log "Removing previous rootfs..."
find "$MOUNT_POINT" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} + ||
    die "Cannot clean target partition"

log "Extracting rootfs with BusyBox tar..."
tar -xjf "$ROOTFS_ARCHIVE" -C "$MOUNT_POINT" ||
    die "Rootfs extraction failed"

sync

[[ -e "$MOUNT_POINT/sbin/init" ]] ||
    die "Extracted rootfs has no /sbin/init"

[[ -f "$MOUNT_POINT/etc/os-version" ]] ||
    die "Extracted rootfs has no /etc/os-version"

EXTRACTED_VERSION=$(tr -d '[:space:]' < "$MOUNT_POINT/etc/os-version")

[[ "$EXTRACTED_VERSION" == "$VERSION" ]] ||
    die "Rootfs version ($EXTRACTED_VERSION) does not match package version ($VERSION)"

log "Rootfs version verified: $EXTRACTED_VERSION"

log "Unmounting target..."
sync
umount "$MOUNT_POINT" || die "Cannot unmount target partition"
MOUNTED=0

rmdir "$MOUNT_POINT"
MOUNT_POINT=""

log "Activating slot $TARGET_SLOT..."
"$ROOTFS_SWITCH" sd "$TARGET_SLOT" || die "Cannot activate new rootfs slot"

echo
log "Firmware $VERSION installed. Rebooting to apply the update."
reboot
