
#!/bin/bash
# rootfs-switch.sh
# Configure boot mode and A/B slot through U-Boot environment.

set -e

usage() {
    echo "Usage:"
    echo "  $0              Show current boot configuration"
    echo "  $0 sd [A|B]     Boot from SD, optionally selecting slot"
    echo "  $0 nfs           Boot from NFS"
    exit 1
}

error() {
    echo "ERROR: $*" >&2
    exit 1
}

# Check arguments
if [ $# -gt 2 ]; then
    usage
fi

if [ $# -eq 0 ]; then
    ACTION="status"
else
    ACTION="$1"
fi

case "$ACTION" in
    sd|nfs|status)
        ;;
    *)
        usage
        ;;
esac

if [ "$ACTION" = "nfs" ] && [ $# -ne 1 ]; then
    usage
fi

if [ "$ACTION" = "status" ] && [ $# -ne 0 ]; then
    usage
fi

if [ "$ACTION" = "sd" ] && [ $# -eq 2 ]; then
    SLOT="${2^^}"
    [[ "$SLOT" == "A" || "$SLOT" == "B" ]] || usage
fi

# Ensure SD boot partition is mounted
if ! mountpoint -q /boot; then
    echo "Mounting SD boot partition..."
    mount /dev/mmcblk0p1 /boot || error "Cannot mount /boot"
fi

[ -f /boot/uboot.env ] || error "/boot/uboot.env not found"

# Check U-Boot environment access
fw_printenv >/dev/null 2>&1 || error "Cannot initialize U-Boot environment"

get_env() {
    fw_printenv -n "$1" 2>/dev/null || true
}

show_status() {
    local mode slot

    mode="$(get_env boot_mode)"
    slot="$(get_env active_slot)"

    # Defaults defined in boot.cmd
    mode="${mode:-sd}"
    slot="${slot:-A}"

    echo "Boot configuration:"
    echo "  Mode: $mode"

    if [ "$mode" = "sd" ]; then
        echo "  Slot: $slot"
    elif [ "$mode" = "nfs" ]; then
        echo "  Slot: ignored (NFS)"
    else
        echo "  WARNING: Unknown boot mode"
    fi
}

case "$ACTION" in
    status)
        show_status
        ;;

    sd)
        echo "Switching to SD..."

        if [ $# -eq 2 ]; then
            fw_setenv active_slot "$SLOT"
        fi

        fw_setenv boot_mode sd

        echo "Done."
        show_status
        echo "Reboot to apply changes."
        ;;

    nfs)
        echo "Switching to NFS..."

        fw_setenv boot_mode nfs

        echo "Done."
        show_status
        echo "Reboot to apply changes."
        ;;
esac
