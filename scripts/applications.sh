#!/usr/bin/env bash
# File: applications.sh
# Stage 4 (User session): Mirror refresh, NVIDIA Optimus, and desktop/utility packages.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck disable=SC1091
source "$SCRIPT_DIR/common.sh"

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Stage 4 installation for Dell G3 3579: updates mirrors with reflector and
installs NVIDIA Optimus drivers, KDE utilities, networking, and media packages.

Options:
  -n, --dry-run   Print commands without executing them
  -h, --help      Show this help message and exit
EOF
}

parse_common_args usage "$@"

log "Detecting GPU hardware..."
if [[ "$DRY_RUN" == "true" ]]; then
    printf '[DRY-RUN] lspci -k | grep -A 2 -E "(VGA|3D)"\n'
else
    lspci -k | grep -A 2 -E "(VGA|3D)" || true
fi

log "Updating pacman mirrorlist via reflector..."
run_cmd sudo reflector --verbose --protocol https --latest 10 --sort rate --save /etc/pacman.d/mirrorlist

PACKAGES=(
    bash-completion nvidia nvidia-utils nvidia-settings nvidia-prime
    git mesa acpi acpi_call openvpn youtube-dl vlc ntfs-3g firefox dolphin
    bluez bluez-utils pulseaudio pulseaudio-alsa pulseaudio-bluetooth
    pulseaudio-equalizer pulseaudio-jack konsole grub-customizer tmux
    firewalld qbittorrent kvantum-qt5 libreoffice-fresh thunderbird zim
    gthumb evince spectacle gnome-disk-utility p7zip tar speedtest-cli
    rsync traceroute base-devel ffmpegthumbs eog
)

log "Installing pacman packages..."
run_cmd sudo pacman -S --needed "${PACKAGES[@]}"

log "Done with application installation. Run yay_packages.sh for AUR packages."
