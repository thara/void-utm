#!/usr/bin/env bash
set -Eeuo pipefail

# Run as root in the Void aarch64 Live ISO, NOT in the installed system.

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
trap 'printf "Installation failed at line %s. Inspect the target and mounted filesystems; do not blindly rerun.\n" "$LINENO" >&2' ERR

if [[ $# -ne 4 ]]; then
    echo "Usage: $0 /dev/vda hostname username github-user" >&2
    exit 2
fi

disk=$1
hostname=$2
username=$3
github_user=$4
target=/mnt
repo=https://repo-default.voidlinux.org/current/aarch64

script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)

[[ $EUID -eq 0 ]] || die "Run as root."
[[ -t 0 ]] || die "An interactive terminal is required (ssh -t)."
[[ $(uname -m) == aarch64 ]] || die "Expected aarch64."
[[ -d /sys/firmware/efi ]] || die "Expected UEFI boot."
mountpoint -q /run/initramfs/live || die "Expected the Void Live ISO."
[[ $disk =~ ^/dev/vd[a-z]$ && -b $disk ]] || die "Expected a VirtIO disk such as /dev/vda."
[[ $hostname =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ && $hostname != *- ]] || die "Invalid hostname."
[[ $username =~ ^[a-z_][a-z0-9_-]{0,30}$ && $username != root ]] || die "Invalid username."
[[ $github_user =~ ^[A-Za-z0-9][A-Za-z0-9-]{0,38}$ && $github_user != *- ]] || die "Invalid GitHub username."
[[ -f $script_dir/configure.sh ]] || die "configure.sh must be next to install.sh."

for tool in lsblk wipefs blockdev sfdisk udevadm mkfs.vfat mkfs.ext4 mount xbps-install xgenfstab xchroot; do
    command -v "$tool" >/dev/null || die "Missing tool: $tool"
done

# Only install to a fresh, writable disk with no partitions or known signatures.
[[ $(lsblk -dn -o TYPE "$disk") == disk ]] || die "Not a whole disk."
[[ $(blockdev --getro "$disk") == 0 ]] || die "Disk is read-only."
[[ $(lsblk -nr -o NAME "$disk" | wc -l) -eq 1 ]] || die "Disk already has child devices."
[[ -z $(lsblk -nr -o MOUNTPOINTS "$disk") ]] || die "Disk is mounted."
signatures=$(wipefs --no-act --noheadings --output TYPE "$disk")
[[ -z $signatures ]] || die "Existing disk signatures: $signatures"
[[ $(blockdev --getsize64 "$disk") -ge 8589934592 ]] || die "Require at least 8 GiB."

mkdir -p "$target"
mountpoint -q "$target" && die "$target is already mounted."
[[ -z $(find "$target" -mindepth 1 -maxdepth 1 -print -quit) ]] || die "$target is not empty."

lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS "$disk"
printf 'This will partition and format %s. Type "ERASE %s" to continue: ' "$disk" "$disk"
read -r confirmation
[[ $confirmation == "ERASE $disk" ]] || die "Aborted."

# 1. GPT, 1 GiB EFI system partition and remaining root partition.
sfdisk "$disk" <<'PARTITIONS'
label: gpt

size=1GiB, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B
type=0FC63DAF-8483-4772-8E79-3D69D8477DE4
PARTITIONS

udevadm settle

esp="${disk}1"
root="${disk}2"
[[ -b $esp && -b $root ]] || die "Expected partitions not found."

# 2. Filesystems and temporary mounts.
mkfs.vfat -F 32 "$esp"
mkfs.ext4 "$root"
mount "$root" "$target"
mkdir -p "$target/boot/efi"
mount "$esp" "$target/boot/efi"

# 3. Bootstrap the installed system (not the live rootfs).
mkdir -p "$target/var/db/xbps/keys"
cp /var/db/xbps/keys/* "$target/var/db/xbps/keys/"
XBPS_ARCH=aarch64 xbps-install -Sy -r "$target" -R "$repo" base-system linux

# 4. Persistent mounts, then configure the new root.
xgenfstab -U "$target" > "$target/etc/fstab"
cat "$target/etc/fstab"

touch "$target/.void-utm-installing"
install -m 0700 "$script_dir/configure.sh" "$target/root/void-utm-configure.sh"
xchroot "$target" /bin/bash /root/void-utm-configure.sh "$hostname" "$username" "$github_user"
rm -f "$target/root/void-utm-configure.sh" "$target/.void-utm-installing"

# 5. Leave the disk in a consistent state; let the operator shut down/eject ISO.
sync
umount -R "$target"
echo "Installation complete. Shut down the live VM, eject the ISO, then boot the disk."
