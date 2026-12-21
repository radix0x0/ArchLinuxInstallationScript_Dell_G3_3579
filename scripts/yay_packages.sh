#!/usr/bin/env bash
# File: yay_packages.sh
# Stage 5 (User session): Build yay AUR helper, install AUR packages, and configure services/OpenVPN.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="$(dirname "$SCRIPT_DIR")/config"

# shellcheck disable=SC1091
source "$SCRIPT_DIR/common.sh"

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Builds yay from AUR (if not installed), installs AUR packages for Dell G3 3579,
enables firewalld, systemd-resolved, bluetooth, and sddm, and optionally stages
the OpenVPN client configuration.

Options:
  -n, --dry-run   Print commands without executing them
  -h, --help      Show this help message and exit
EOF
}

parse_common_args usage "$@"
load_config "$CONFIG_DIR/install.env"

ENABLE_OPENVPN="${ENABLE_OPENVPN:-true}"

if ! command -v yay &>/dev/null; then
    log "Installing yay AUR helper..."
    YAY_BUILD_DIR="$HOME/yay"
    run_cmd rm -rf "$YAY_BUILD_DIR"
    run_cmd git clone https://aur.archlinux.org/yay.git "$YAY_BUILD_DIR"
    if [[ "$DRY_RUN" == "true" ]]; then
        printf '[DRY-RUN] (cd %s && makepkg -si)\n' "$YAY_BUILD_DIR"
    else
        cd "$YAY_BUILD_DIR" || exit 1
        makepkg -si
    fi
else
    log "yay is already installed; skipping build."
fi

AUR_PACKAGES=(
    visual-studio-code-bin
    openvpn-update-systemd-resolved
    aic94xx-firmware
    wd719x-firmware
)

log "Installing AUR packages..."
run_cmd yay -S --needed "${AUR_PACKAGES[@]}"

log "Enabling system services..."
for svc in firewalld.service systemd-resolved.service bluetooth.service; do
    run_cmd sudo systemctl start "$svc"
    run_cmd sudo systemctl enable "$svc"
done

if [[ "$ENABLE_OPENVPN" == "true" && -f "$CONFIG_DIR/client.conf" ]]; then
    log "Staging OpenVPN client configuration..."
    run_cmd sudo mkdir -p /etc/openvpn/client
    run_cmd sudo cp "$CONFIG_DIR/client.conf" /etc/openvpn/client/
fi

run_cmd sudo systemctl enable sddm.service
