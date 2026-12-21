#!/usr/bin/env bash
# File: recommend.sh
# Stage 3 (Post-boot): Mirror refresh, user setup, Xorg, Intel graphics, and KDE Plasma.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")/config"

# shellcheck disable=SC1091
source "$SCRIPT_DIR/common.sh"

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Stage 3 post-boot setup for Dell G3 3579: NetworkManager, reflector mirrors,
non-root wheel user creation, Xorg + Intel video, KDE Plasma, and applications.sh.

Options:
  -n, --dry-run   Print commands without executing them
  -h, --help      Show this help message and exit
EOF
}

parse_common_args usage "$@"
load_config "$CONFIG_DIR/install.env"

USERNAME="${USERNAME:-matrix}"

log "Enabling and starting NetworkManager..."
run_cmd systemctl enable NetworkManager.service
run_cmd systemctl start NetworkManager.service

log "Installing reflector, sudo, and vi..."
run_cmd pacman -S --needed reflector sudo vi

log "Updating pacman mirrorlist via reflector..."
run_cmd reflector --verbose --protocol https --latest 10 --sort rate --save /etc/pacman.d/mirrorlist

if ! id "$USERNAME" &>/dev/null; then
    log "Creating user '$USERNAME' and adding to wheel group..."
    run_cmd useradd -m -G wheel "$USERNAME"
    log "Set password for '$USERNAME':"
    run_cmd passwd "$USERNAME"
    log "Ensure '%wheel ALL=(ALL:ALL) ALL' is uncommented in /etc/sudoers."
    run_cmd visudo
else
    log "User '$USERNAME' already exists; ensuring wheel group membership..."
    run_cmd usermod -aG wheel "$USERNAME"
fi

log "Installing Xorg display server and Intel video drivers..."
run_cmd sudo pacman -S --needed xorg-server xorg-apps xf86-video-intel mesa

log "Installing KDE Plasma desktop and SDDM..."
run_cmd sudo pacman -S --needed plasma-desktop sddm plasma xdg-user-dirs
run_cmd sudo systemctl enable sddm.service
run_cmd sudo systemctl enable NetworkManager.service
run_cmd sudo pacman -Sy archlinux-keyring

log "Running Stage 4 package installation (applications.sh)..."
if [[ "$DRY_RUN" == "true" ]]; then
    run_cmd bash "$SCRIPT_DIR/applications.sh" --dry-run
else
    bash "$SCRIPT_DIR/applications.sh"
fi

log "Stage 3 complete. Reboot when ready."
