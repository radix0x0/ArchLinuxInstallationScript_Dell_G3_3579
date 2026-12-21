#!/usr/bin/env bash
# File: InstallPt1.sh
# Stage 1 (Live ISO): Partition formatting (standard or LUKS2+LVM+TPM2), pacstrap, fstab, and chroot prep.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_DIR="$ROOT_DIR/config"

# shellcheck disable=SC1091
source "$SCRIPT_DIR/common.sh"

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Stage 1 Arch Linux installation for Dell G3 3579 from the live ISO.
Reads partition, timezone, and optional LUKS2/LVM/TPM2 settings from config/install.env.

Options:
  -n, --dry-run   Print commands without executing them
  -h, --help      Show this help message and exit
EOF
}

parse_common_args usage "$@"
load_config "$CONFIG_DIR/install.env"

EFI_PART="${EFI_PART:-/dev/sda1}"
ROOT_PART="${ROOT_PART:-/dev/sda8}"
HOME_PART="${HOME_PART:-/dev/sda9}"
SWAP_PART="${SWAP_PART:-/dev/sda10}"
USE_LUKS="${USE_LUKS:-false}"
LUKS_PART="${LUKS_PART:-/dev/sda2}"
LUKS_MAPPER_NAME="${LUKS_MAPPER_NAME:-cryptlvm}"
LVM_VG_NAME="${LVM_VG_NAME:-dellvg}"
LVM_SWAP_SIZE="${LVM_SWAP_SIZE:-16G}"
LVM_ROOT_SIZE="${LVM_ROOT_SIZE:-120G}"
LVM_HOME_SIZE="${LVM_HOME_SIZE:-100%FREE}"
ENABLE_TPM2="${ENABLE_TPM2:-true}"
TPM2_WITH_PIN="${TPM2_WITH_PIN:-yes}"
TIMEZONE="${TIMEZONE:-Asia/Kolkata}"

log "Checking internet connectivity..."
run_cmd ping -c 4 google.com

log "Configuring system clock and timezone ($TIMEZONE)..."
run_cmd timedatectl set-ntp true
run_cmd timedatectl set-timezone "$TIMEZONE"
run_cmd timedatectl status

if [[ "$USE_LUKS" == "true" ]]; then
    log "Formatting $LUKS_PART with LUKS2 and creating LVM group $LVM_VG_NAME..."
    run_cmd cryptsetup --type luks2 --cipher aes-xts-plain64 --hash sha512 \
        --iter-time 2000 --key-size 512 --pbkdf argon2id --use-urandom \
        --verify-passphrase luksFormat "$LUKS_PART"

    if [[ "$ENABLE_TPM2" == "true" ]]; then
        log "Enrolling TPM2 device (with PIN: $TPM2_WITH_PIN) on $LUKS_PART..."
        run_cmd systemd-cryptenroll "$LUKS_PART" --wipe-slot=empty \
            --tpm2-with-pin="$TPM2_WITH_PIN" --tpm2-device=auto
    fi

    run_cmd cryptsetup open "$LUKS_PART" "$LUKS_MAPPER_NAME"
    run_cmd pvcreate "/dev/mapper/$LUKS_MAPPER_NAME"
    run_cmd vgcreate "$LVM_VG_NAME" "/dev/mapper/$LUKS_MAPPER_NAME"
    run_cmd lvcreate -L "$LVM_SWAP_SIZE" "$LVM_VG_NAME" -n swap
    run_cmd lvcreate -L "$LVM_ROOT_SIZE" "$LVM_VG_NAME" -n root
    if [[ "$LVM_HOME_SIZE" == *%FREE ]]; then
        run_cmd lvcreate -l "$LVM_HOME_SIZE" "$LVM_VG_NAME" -n home
    else
        run_cmd lvcreate -L "$LVM_HOME_SIZE" "$LVM_VG_NAME" -n home
    fi

    ROOT_PART="/dev/$LVM_VG_NAME/root"
    HOME_PART="/dev/$LVM_VG_NAME/home"
    SWAP_PART="/dev/$LVM_VG_NAME/swap"
    PACSTRAP_EXTRA=(lvm2)
else
    PACSTRAP_EXTRA=()
fi

log "Formatting filesystems (root=$ROOT_PART, home=$HOME_PART, swap=$SWAP_PART, efi=$EFI_PART)..."
run_cmd mkfs.ext4 "$ROOT_PART"
run_cmd mkfs.ext4 "$HOME_PART"
run_cmd mkswap "$SWAP_PART"
run_cmd swapon "$SWAP_PART"
run_cmd mkfs.fat -F32 "$EFI_PART"

log "Mounting target filesystems..."
run_cmd mount "$ROOT_PART" /mnt
run_cmd mkdir -p /mnt/home /mnt/boot
run_cmd mount "$EFI_PART" /mnt/boot
run_cmd mount "$HOME_PART" /mnt/home

log "Installing base system with pacstrap..."
run_cmd pacstrap /mnt base linux linux-firmware vim man-db man-pages networkmanager "${PACSTRAP_EXTRA[@]}"

log "Generating /mnt/etc/fstab..."
if [[ "$DRY_RUN" == "true" ]]; then
    printf '[DRY-RUN] genfstab -U /mnt >> /mnt/etc/fstab\n'
else
    genfstab -U /mnt >> /mnt/etc/fstab
    cat /mnt/etc/fstab
fi

log "Copying installation scripts and config into /mnt/root/arch-install..."
run_cmd mkdir -p /mnt/root/arch-install
run_cmd cp -r "$ROOT_DIR/scripts" "$ROOT_DIR/config" /mnt/root/arch-install/

log "Entering chroot (/mnt). Run /root/arch-install/scripts/InstallPt2.sh inside chroot."
run_cmd arch-chroot /mnt
