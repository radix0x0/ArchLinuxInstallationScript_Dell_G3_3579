#!/usr/bin/env bash
# File: InstallPt2.sh
# Stage 2 (Chroot): Timezone, localization, GRUB EFI bootloader, os-prober, and Intel microcode.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")/config"

# shellcheck disable=SC1091
source "$SCRIPT_DIR/common.sh"

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Stage 2 Arch Linux installation inside arch-chroot /mnt.
Reads timezone, locale, hostname, and bootloader settings from config/install.env.

Options:
  -n, --dry-run   Print commands without executing them
  -h, --help      Show this help message and exit
EOF
}

parse_common_args usage "$@"
load_config "$CONFIG_DIR/install.env"

TIMEZONE="${TIMEZONE:-Asia/Kolkata}"
LOCALE="${LOCALE:-en_US.UTF-8}"
HOSTNAME="${HOSTNAME:-anonymous}"
BOOTLOADER_ID="${BOOTLOADER_ID:-Arch}"
ENABLE_OS_PROBER="${ENABLE_OS_PROBER:-true}"
EFI_PART="${EFI_PART:-/dev/sda1}"

log "Configuring timezone ($TIMEZONE) and hardware clock..."
run_cmd ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
run_cmd hwclock --systohc

log "Configuring localization ($LOCALE)..."
run_cmd cp "$CONFIG_DIR/locale.gen" /etc/
run_cmd locale-gen
if [[ "$DRY_RUN" == "true" ]]; then
    printf '[DRY-RUN] printf "LANG=%s\\n" > /etc/locale.conf\n' "$LOCALE"
else
    printf 'LANG=%s\n' "$LOCALE" > /etc/locale.conf
    cat /etc/locale.conf
fi

log "Configuring hostname ($HOSTNAME) and hosts..."
if [[ "$DRY_RUN" == "true" ]]; then
    printf '[DRY-RUN] printf "%s\\n" > /etc/hostname\n' "$HOSTNAME"
else
    printf '%s\n' "$HOSTNAME" > /etc/hostname
    cat /etc/hostname
fi
run_cmd cp "$CONFIG_DIR/hosts" /etc/
if [[ "$DRY_RUN" != "true" ]]; then
    cat /etc/hosts
fi

log "Set root password:"
run_cmd passwd

log "Installing GRUB, EFI boot manager, and Intel microcode..."
BOOT_PKGS=(grub efibootmgr intel-ucode)
if [[ "$ENABLE_OS_PROBER" == "true" ]]; then
    BOOT_PKGS+=(os-prober)
fi
run_cmd pacman -S --needed "${BOOT_PKGS[@]}"

if [[ "$ENABLE_OS_PROBER" == "true" ]]; then
    run_cmd os-prober || warn "os-prober returned non-zero (no other OS detected)"
fi

run_cmd grub-install --target=x86_64-efi --efi-directory=/boot/ --bootloader-id="$BOOTLOADER_ID"

if [[ -n "$EFI_PART" ]]; then
    run_cmd mkdir -p /mnt2
    run_cmd mount "$EFI_PART" /mnt2
fi

run_cmd grub-mkconfig -o /boot/grub/grub.cfg

log "Enabling NetworkManager..."
run_cmd systemctl enable NetworkManager.service

log "Chroot setup complete. Exit chroot, reboot, and remove the installation media."
