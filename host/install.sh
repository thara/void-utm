#!/usr/bin/env bash
set -euo pipefail

vm_name=${1:?VM name required}
ssh_port=${2:?SSH port required}
hostname=${3:?Hostname required}
username=${4:?Username required}
github_user=${5:?GitHub username required}

cd "$(dirname "${BASH_SOURCE[0]}")/.."

live_host=anon@127.0.0.1
installed_host="$username@127.0.0.1"

has_live_drive=$(osascript - "$vm_name" <<'APPLESCRIPT'
on run argv
    tell application "UTM"
        set vm to virtual machine named (item 1 of argv)
        set cfg to configuration of vm

        repeat with d in (drives of cfg)
            if removable of d then
                return true
            end if
        end repeat

        return false
    end tell
end run
APPLESCRIPT
)

if [[ "$has_live_drive" == false ]]; then
    echo "Already installed: $vm_name"
    exit 0
fi

echo "Waiting for Live SSH..."

until nc -z 127.0.0.1 "$ssh_port"; do
    sleep 2
done

ssh-keygen -R "[127.0.0.1]:$ssh_port" 2>/dev/null || true

scp -P "$ssh_port" \
    guest/install.sh \
    guest/configure.sh \
    "$live_host:/tmp/"

ssh -t -p "$ssh_port" "$live_host" \
    "sudo bash /tmp/install.sh /dev/vda '$hostname' '$username' '$github_user'"

echo "Shutting down Live VM..."

ssh -p "$ssh_port" "$live_host" \
    'sudo -n poweroff' || true

echo "Waiting for VM to stop..."

until [[ $(osascript - "$vm_name" <<'APPLESCRIPT'
on run argv
    tell application "UTM"
        return status of virtual machine named (item 1 of argv) as text
    end tell
end run
APPLESCRIPT
) == stopped ]]; do
    sleep 2
done

echo "Ejecting Live ISO..."

make eject VM_NAME="$vm_name"

ssh-keygen -R "[127.0.0.1]:$ssh_port" 2>/dev/null || true

echo "Starting installed VM..."

make start VM_NAME="$vm_name"

echo "Waiting for SSH..."

until nc -z 127.0.0.1 "$ssh_port"; do
    sleep 2
done

ssh -p "$ssh_port" \
    -o PasswordAuthentication=no \
    -o KbdInteractiveAuthentication=no \
    "$installed_host" 'hostname'

echo "Installation complete."
