
#!/usr/bin/env bash
set -euo pipefail

# --------------------------------------------------
# Configuration
# --------------------------------------------------

REMOTE_USER="root"
REMOTE_DIR="/data/.firmwares"

# --------------------------------------------------
# Arguments
# --------------------------------------------------

if [[ $# -ne 2 ]]; then
    echo "Usage: $0 <remote-ip> <firmware-package.tar.gz>"
    echo "Example:"
    echo "  $0 192.168.1.100 deploy/updates/chess-station-update-0.0.1.tar.gz"
    exit 1
fi

REMOTE_IP="$1"
PACKAGE="$2"

REMOTE="$REMOTE_USER@$REMOTE_IP"

# --------------------------------------------------
# Dependencies
# --------------------------------------------------

for cmd in ssh scp; do
    command -v "$cmd" >/dev/null || {
        echo "ERROR: Missing dependency: $cmd"
        exit 1
    }
done

# --------------------------------------------------
# Validate package
# --------------------------------------------------

if [[ ! -f "$PACKAGE" ]]; then
    echo "ERROR: Firmware package not found:"
    echo "  $PACKAGE"
    exit 1
fi

if [[ "$PACKAGE" != *.tar.gz ]]; then
    echo "ERROR: Firmware package must be a .tar.gz file"
    exit 1
fi

PACKAGE="$(realpath "$PACKAGE")"
PACKAGE_NAME="$(basename "$PACKAGE")"

echo "Firmware package: $PACKAGE"
echo "Remote target:    $REMOTE"

# --------------------------------------------------
# Prepare remote directory
# --------------------------------------------------

echo
echo "Preparing remote directory..."

ssh "$REMOTE" "mkdir -p '$REMOTE_DIR'"

# --------------------------------------------------
# Copy firmware
# --------------------------------------------------

echo
echo "Copying firmware..."

scp "$PACKAGE" "$REMOTE:$REMOTE_DIR/"

# --------------------------------------------------
# Extract firmware
# --------------------------------------------------

echo
echo "Extracting firmware..."

ssh "$REMOTE" \
    "tar -xzf '$REMOTE_DIR/$PACKAGE_NAME' -C '$REMOTE_DIR'"

# --------------------------------------------------
# Summary
# --------------------------------------------------

echo
echo "Firmware uploaded and extracted successfully!"
echo "Remote directory: $REMOTE_DIR"
echo "Package: $PACKAGE_NAME"
