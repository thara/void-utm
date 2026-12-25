#!/usr/bin/env bash
set -Eeuo pipefail

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[[ $# -eq 3 ]] || die "Usage: $0 hostname username github-user"
[[ $EUID -eq 0 ]] || die "Must run in installer chroot."
[[ -t 0 ]] || die "Interactive terminal required."

hostname=$1
username=$2
github_user=$3

[[ $hostname =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ && $hostname != *- ]] || die "Invalid hostname."
[[ $username =~ ^[a-z_][a-z0-9_-]{0,30}$ && $username != root ]] || die "Invalid username."
[[ $github_user =~ ^[A-Za-z0-9][A-Za-z0-9-]{0,38}$ && $github_user != *- ]] || die "Invalid GitHub username."

# 1. Basic OS settings.

printf '%s\n' "$hostname" > /etc/hostname

sed -i -E \
    '/^[[:space:]]*(export[[:space:]]+)?TIMEZONE=/s/^/#/' \
    /etc/rc.conf
ln -sf /usr/share/zoneinfo/Asia/Tokyo /etc/localtime

sed -i \
    's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' \
    /etc/default/libc-locales
xbps-reconfigure -f glibc-locales
printf '%s\n' LANG=en_US.UTF-8 > /etc/locale.conf

# 2. Packages required for first boot and remote access.

mountpoint -q /boot/efi || die "EFI partition is not mounted."
xbps-install -Sy \
    grub-arm64-efi \
    dhcpcd \
    openssh \
    sudo \
    vim \
    curl \
    ca-certificates

# 3. Local accounts.

echo "Set the new root password:"
passwd root

if ! id "$username" >/dev/null 2>&1; then
    useradd -m -G wheel -s /bin/bash "$username"
fi

usermod -aG wheel "$username"

echo "Set the password for $username (also used for sudo):"
passwd "$username"

if ! grep -Fxq '%wheel ALL=(ALL) ALL' /etc/sudoers; then
    printf '\n%%wheel ALL=(ALL) ALL\n' >> /etc/sudoers
fi

visudo -c

# 4. Import GitHub public keys.

keys=$(mktemp)
ssh_config=$(mktemp)

trap 'rm -f "$keys" "$ssh_config"' EXIT

curl --fail --silent --show-error --location --retry 3 \
    "https://github.com/${github_user}.keys" \
    -o "$keys"

[[ -s $keys ]] || die "GitHub returned no public keys."

echo "Review fingerprints for GitHub account $github_user:"
ssh-keygen -lf "$keys"

read -r -p 'Authorize ALL of these public keys? [y/N] ' answer
[[ $answer == y || $answer == Y ]] || die "Key import aborted."

home=$(getent passwd "$username" | cut -d: -f6)
group=$(id -gn "$username")

[[ -n $home && -d $home ]] || die "User home directory not found."

install -d \
    -m 0700 \
    -o "$username" \
    -g "$group" \
    "$home/.ssh"

install \
    -m 0600 \
    -o "$username" \
    -g "$group" \
    "$keys" \
    "$home/.ssh/authorized_keys"

# 5. Configure OpenSSH.

{
    printf '%s\n' \
        'PermitRootLogin no' \
        'PubkeyAuthentication yes' \
        'PasswordAuthentication no' \
        'KbdInteractiveAuthentication no' \
        'AuthenticationMethods publickey'

    cat /etc/ssh/sshd_config
} > "$ssh_config"

install -m 0644 "$ssh_config" /etc/ssh/sshd_config

ssh-keygen -A
sshd -t

# 6. Enable runit services for next boot.

for service in dhcpcd sshd; do
    [[ -x /etc/sv/$service/run ]] || die "Missing service: $service"

    ln -sfnT \
        "/etc/sv/$service" \
        "/etc/runit/runsvdir/default/$service"
done

# 7. Install the UEFI bootloader.

grub-install \
    --target=arm64-efi \
    --efi-directory=/boot/efi \
    --bootloader-id=Void

xbps-reconfigure -fa

[[ -s /boot/grub/grub.cfg ]] || die "Missing GRUB config."
[[ -s /boot/efi/EFI/Void/grubaa64.efi ]] || die "Missing EFI bootloader."

echo "SSH host key fingerprint for the installed system:"
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
