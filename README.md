<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="./assets/banner-light.svg">
    <img alt="Arch Dell G3 3579" src="./assets/banner-dark.svg" width="100%">
  </picture>
</div>

# ArchLinuxInstallationScript_Dell_G3_3579

Arch Linux installation scripts and configuration profile tailored for the **Dell G3 3579** (Intel Coffee Lake + NVIDIA Optimus hybrid graphics), supporting both dual-boot standard partitioning and **LUKS2 + LVM + TPM2 PIN** full-disk encryption.


## Live Dry-Run Preview

<p align="center">
  <img src="./assets/demo-preview.svg" alt="Arch Dell G3 3579 - Live Dry-Run Preview" width="100%">
</p>

## Architecture

| Stage | Script | Environment | Purpose |
| :--- | :--- | :--- | :--- |
| 1 | `scripts/InstallPt1.sh` | Live ISO | Clock/NTP, standard or LUKS2+LVM+TPM2 partitioning, `pacstrap`, `genfstab`, chroot staging |
| 2 | `scripts/InstallPt2.sh` | `arch-chroot /mnt` | Timezone, locale, root password, GRUB EFI, `os-prober`, Intel microcode |
| 3 | `scripts/recommend.sh` | First Boot (root) | NetworkManager, `reflector`, non-root `wheel` user, Xorg + Intel video, KDE Plasma + SDDM |
| 4 | `scripts/applications.sh` | User Session | NVIDIA Optimus (`nvidia-prime`), `acpi_call`, OpenVPN, KDE & desktop utilities |
| 5 | `scripts/yay_packages.sh` | User Session | Builds `yay`, installs AUR packages, enables `firewalld`/`systemd-resolved`/`bluetooth`, stages OpenVPN |

### LUKS2 + LVM + TPM2 PIN Flow (Optional Encrypted Mode)

When `USE_LUKS="true"` is set in [`config/install.env`](config/install.env), `InstallPt1.sh` provisions an encrypted LVM stack sealed to the laptop's TPM2 chip with a boot PIN:

```mermaid
flowchart TD
    A["Dell G3 3579 UEFI + TPM 2.0"] --> B["EFI System Partition (EFI_PART, FAT32)"]
    B --> C["GRUB2 + Initramfs (sd-encrypt, lvm2)"]
    C --> D{"TPM2 Auto-Unlock + PIN"}
    D -- "Valid TPM2 PCR + PIN" --> E["LUKS2 Container (/dev/mapper/cryptlvm)"]
    D -- "Fallback" --> F["LUKS2 Passphrase / Recovery Key"]
    F --> E
    E --> G["LVM Volume Group (LVM_VG_NAME)"]
    G --> H["swap (LVM_SWAP_SIZE)"]
    G --> I["root (LVM_ROOT_SIZE, ext4)"]
    G --> J["home (LVM_HOME_SIZE, ext4)"]
```

## Configuration Guide (`config/install.env`)

All scripts source [`config/install.env`](config/install.env) so no block device paths are hardcoded in the scripts:

| Variable | Default | Description |
| :--- | :--- | :--- |
| `EFI_PART` | `/dev/sda1` | Shared or dedicated EFI System Partition (FAT32) |
| `ROOT_PART` | `/dev/sda8` | Root partition (used when `USE_LUKS="false"`) |
| `HOME_PART` | `/dev/sda9` | Home partition (used when `USE_LUKS="false"`) |
| `SWAP_PART` | `/dev/sda10` | Swap partition (used when `USE_LUKS="false"`) |
| `USE_LUKS` | `false` | Set `true` to format `LUKS_PART` with LUKS2 + LVM + TPM2 instead of raw partitions |
| `LUKS_PART` | `/dev/sda2` | Target partition when `USE_LUKS="true"` |
| `LUKS_MAPPER_NAME` | `cryptlvm` | Device-mapper name for unlocked LUKS2 volume |
| `LVM_VG_NAME` | `dellvg` | LVM Volume Group name |
| `ENABLE_TPM2` | `true` | Enroll TPM2 on `LUKS_PART` (`systemd-cryptenroll`) |
| `TPM2_WITH_PIN` | `yes` | Require a TPM2 PIN at boot (`yes` / `no`) |
| `TIMEZONE` | `Asia/Kolkata` | System timezone under `/usr/share/zoneinfo` |
| `HOSTNAME` | `anonymous` | System hostname |
| `ENABLE_OS_PROBER` | `true` | Run `os-prober` in `InstallPt2.sh` for Windows dual-boot detection |
| `USERNAME` | `matrix` | Non-root `wheel` user created in `recommend.sh` |
| `ENABLE_OPENVPN` | `true` | Copy `config/client.conf` to `/etc/openvpn/client/` in `yay_packages.sh` |

> [!WARNING]
> Double-check `EFI_PART`, `ROOT_PART`, `HOME_PART`, and `SWAP_PART` (or `LUKS_PART`) with `lsblk` before running `InstallPt1.sh`, especially on dual-boot systems with Windows on NVMe (`/dev/nvme0n1p*`) and SATA (`/dev/sda*`).

## Execution Order

All scripts support `--help` (`-h`) and `--dry-run` (`-n`) to preview commands without modifying the system:

```bash
./scripts/InstallPt1.sh --dry-run
```

1. **Partition & configure:** Partition the target drive (`cfdisk`), edit `config/install.env`, and run:
   ```bash
   ./scripts/InstallPt1.sh
   ```
2. **Inside chroot (`arch-chroot /mnt`):**
   ```bash
   /root/arch-install/scripts/InstallPt2.sh
   ```
   Exit chroot, reboot, and remove the installation media.
3. **First boot (as `root`):**
   ```bash
   /root/arch-install/scripts/recommend.sh
   ```
   (`recommend.sh` sets up the `wheel` user, Xorg, KDE Plasma, and invokes `applications.sh`.)
4. **AUR packages & services (as `$USERNAME`):**
   ```bash
   /root/arch-install/scripts/yay_packages.sh
   ```

## Dell G3 3579 Hardware Notes

- **Hybrid Graphics (Intel UHD 630 + NVIDIA GTX 1050 / 1050 Ti):** `recommend.sh` installs `xf86-video-intel` and `mesa` for the primary display, while `applications.sh` installs `nvidia`, `nvidia-utils`, `nvidia-settings`, `nvidia-prime`, and `acpi_call`. Launch GPU-intensive apps on the dGPU with `prime-run <command>`.
- **Storage & Dual-Boot:** Many G3 3579 units ship with an M.2 NVMe SSD (`/dev/nvme0n1`) plus a 2.5" SATA drive (`/dev/sda`). If dual-booting Windows, ensure `SATA Operation` is set to **AHCI** (not RAID On) in BIOS so Linux can see the NVMe controller, and keep `ENABLE_OS_PROBER="true"`.
- **CPU Microcode:** `InstallPt2.sh` installs `intel-ucode` and regenerates `grub.cfg` for Coffee Lake (`i5-8300H` / `i7-8750H`) stability and security mitigations.
- **Networking & Bluetooth:** `yay_packages.sh` enables `systemd-resolved`, `firewalld`, and `bluetooth.service`, plus `aic94xx-firmware` and `wd719x-firmware` to silence `mkinitcpio` missing-firmware warnings.
