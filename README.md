# void-utm

A tool for creating reproducible Void Linux (aarch64 / glibc) virtual machines in UTM on Apple Silicon Mac.

Ultimately, the goal is to enable the entire process—from a clean environment to VM creation, OS installation, establishing an SSH connection, and setting up the development environment—to be executed via a Makefile.

> At present, the end-to-end workflow up to VM creation, Live ISO boot, Void Linux installation onto the virtual disk, ISO ejection, and key-based SSH login verification (`make up`) is implemented. Provisioning (`make provision`) and convenience targets (`make ssh`, `make console`) are not yet implemented.

## Prerequisites

- Apple Silicon Mac
- [UTM](https://mac.getutm.app/) (Allow operations via AppleScript)
- `make`, `bash`, `curl`, `shasum`, `osascript`, `ssh`, `scp`, `ssh-keygen`, `nc`
- A GitHub account with at least one SSH public key registered (and the matching private key available locally for post-install SSH verification)

## Quick start

Create a VM, boot from the Live ISO, install Void Linux onto the virtual disk, eject the ISO, and verify SSH access in a single command:

```sh
make up \
    VM_USERNAME=youruser \
    GITHUB_USERNAME=yourgithubuser
```

To customize VM settings:

```sh
make up \
    VM_NAME=void-dev \
    VM_CPU=8 \
    VM_MEMORY_MIB=8192 \
    VM_DISK_MIB=65536 \
    SSH_PORT=2223 \
    VM_HOSTNAME=void-dev \
    VM_USERNAME=youruser \
    GITHUB_USERNAME=yourgithubuser
```

Since `make up` runs `make create` (which depends on `make download`), `make start`, and `make install` in order, the ISO is fetched and verified automatically if it is not already cached.

You can also run each step individually:

```sh
make download
make create
make start
make install VM_USERNAME=youruser GITHUB_USERNAME=yourgithubuser
```

During `make install` (or `make up`), you will be prompted interactively to:

1. Authenticate to the Live ISO over SSH as `anon` (default password: `voidlinux`) and confirm `sudo`
2. Confirm disk partitioning and formatting by typing `ERASE /dev/vda`
3. Set the `root` password and the new user password
4. Review and approve the SSH public key fingerprints fetched from `https://github.com/<GITHUB_USERNAME>.keys`

Once installation finishes, the host script shuts down the Live VM, ejects the Live ISO, starts the VM from the virtual disk, and verifies key-based SSH login. You can then connect via SSH:

```sh
ssh -p 2222 youruser@127.0.0.1
```

## Commands

| Command          | Description                                                        | Status      |
| ---------------- | ------------------------------------------------------------------ | ----------- |
| `make up`        | Create VM, start it, and install Void Linux                        | Implemented |
| `make download`  | Download ISO and perform SHA-256 verification                      | Implemented |
| `make create`    | Create VM with VirtIO display, disk, ISO, and SSH port forwarding  | Implemented |
| `make start`     | Start VM                                                           | Implemented |
| `make stop`      | Stop VM                                                            | Implemented |
| `make status`    | Check VM status                                                    | Implemented |
| `make eject`     | Eject removable ISO drive from a stopped VM                        | Implemented |
| `make install`   | Install Void Linux onto the virtual disk, eject ISO, and test SSH  | Implemented |
| `make destroy`   | Delete a stopped VM and its data                                   | Implemented |
| `make clean`     | Remove ISO cache                                                   | Implemented |
| `make console`   | Connect to guest console                                           | TODO        |
| `make ssh`       | SSH into installed OS                                              | TODO        |
| `make provision` | Set up development environment                                     | TODO        |

## Configuration

| Variable          | Default                                               |
| ----------------- | ----------------------------------------------------- |
| `VM_NAME`         | `void-linux`                                          |
| `VM_CPU`          | `4`                                                   |
| `VM_MEMORY_MIB`   | `4096`                                                |
| `VM_DISK_MIB`     | `32768`                                               |
| `SSH_PORT`        | `2222`                                                |
| `VM_HOSTNAME`     | `$(VM_NAME)`                                          |
| `VM_USERNAME`     | `thara`                                               |
| `GITHUB_USERNAME` | `thara`                                               |
| `VOID_RELEASE`    | `20250202`                                            |
| `VOID_MIRROR`     | `https://repo-default.voidlinux.org/live/current`     |
| `VOID_ISO_SHA256` | `29516e4c...9cc1a79` (pinned in `Makefile`)           |
| `ISO_PATH`        | `.cache/void-live-aarch64.iso`                        |

The setup creates an ARM64 (`aarch64`) VM using QEMU + HVF and UEFI, with a VirtIO GPU display (`virtio-gpu-pci`), a VirtIO system disk, and emulated networking forwarding `127.0.0.1:$(SSH_PORT)` to guest port `22`. The guest OS is Void Linux (`aarch64`, glibc base) configured with `Asia/Tokyo` timezone and `en_US.UTF-8` locale.

A GUI desktop environment is not installed.

## Repository layout

A structure that includes the current implementation as well as files planned for future addition.

```text
.
├── Makefile
├── README.md
├── .gitignore
├── host/
│   ├── create-vm.applescript
│   ├── start-vm.applescript
│   ├── stop-vm.applescript
│   ├── status-vm.applescript
│   ├── destroy-vm.applescript
│   ├── eject-iso.applescript
│   ├── install.sh
│   ├── console.sh              # TODO
│   └── ssh.sh                  # TODO
├── guest/
│   ├── install.sh
│   ├── configure.sh
│   └── provision.sh            # TODO
├── config/
│   ├── packages.txt            # TODO
│   └── services.txt            # TODO
└── .cache/                     # ignored
    └── void-live-aarch64.iso
```

Do not include `.cache/`, `.state/`, or private keys in Git.

Keep the OS installation separate from the configuration of the user environment.

## Roadmap

### 1. VM lifecycle

- [x] Download ISO and verify using a fixed SHA-256 hash
- [x] Create VM using UTM AppleScript (with VirtIO display and SSH port forwarding)
- [x] Identify VMs by name (`VM_NAME`) and skip creation if a VM with the same name already exists
- [x] Implement `start`, `stop`, `status`, `eject`, `destroy`, and `clean` commands
- [x] Orchestrate full creation and installation via `make up`
- [ ] Automate console connection

### 2. Live ISO boot

- [x] Add VirtIO display hardware (`virtio-gpu-pci`) to the VM configuration
- [x] Expose Live ISO SSH via localhost port forwarding (`127.0.0.1:$(SSH_PORT) -> 22`)
- [x] Validate ARM64, UEFI, Live ISO environment, and VirtIO disk in `guest/install.sh`

The default credentials for the Live ISO are `anon` / `voidlinux` (used by `host/install.sh` over SSH) and `root` / `voidlinux` (console).

These passwords are not carried over to the installed system.

### 3. OS installation

Since the aarch64 version of the Live ISO does not support `void-installer`, installation follows the official chroot installation procedure via `guest/install.sh` and `guest/configure.sh`.

- [x] Verify the target disk is whole, writable, unmounted, at least 8 GiB, and has no existing partitions or signatures
- [x] Create a GPT, an EFI System Partition (FAT32, 1 GiB), and a root partition (ext4)
- [x] Mount the partitions to `/mnt` and `/mnt/boot/efi`
- [x] Import trusted XBPS keys, then install `base-system` and `linux`
- [x] Generate an `fstab` file using UUIDs (`xgenfstab -U`)
- [x] Configure hostname, locale (`en_US.UTF-8`), timezone (`Asia/Tokyo`), `root` password, and a `wheel`/`sudo` user account within `xchroot`
- [x] Install `grub-arm64-efi`, `dhcpcd`, `openssh`, `sudo`, `vim`, `curl`, and `ca-certificates`
- [x] Enable `dhcpcd` and `sshd` runit services
- [x] Install GRUB for `arm64-efi` and regenerate initramfs (`xbps-reconfigure -fa`)
- [x] Eject the ISO (`host/eject-iso.applescript`) and boot from the virtual disk
- [x] Automate execution from the host side (`host/install.sh`, `make install`, `make up`)
- [ ] Make timezone/locale configurable and avoid hardcoding `/dev/vda` in `host/install.sh`

Disk initialization is a destructive operation. `guest/install.sh` refuses to proceed if the disk has existing partitions or signatures and requires explicit confirmation (`ERASE /dev/vda`).

Do not use the `install` process as a means to re-apply configurations to an existing system.

### 4. SSH

- [x] Establish a connection path from the Mac to the guest via UTM emulated networking with port forwarding restricted to `127.0.0.1`
- [x] Register SSH public keys for the guest user from GitHub (`https://github.com/<user>.keys`) with interactive fingerprint approval
- [x] Display the installed system's SSH host key fingerprint (`ssh_host_ed25519_key.pub`) during configuration
- [x] Disable SSH root login, password authentication, and keyboard-interactive authentication (`AuthenticationMethods publickey`)
- [x] Verify key-based SSH connectivity after first boot from disk
- [ ] Implement `make ssh`

### 5. Provisioning

Make `guest/provision.sh` idempotent so that it can be applied repeatedly after installation.

- [ ] Define a list of packages (e.g., git, vim, tmux, go, ripgrep, fzf, jq) in `config/packages.txt`
- [ ] Define a list of runit services in `config/services.txt`
- [ ] Set up dotfiles and development tools
- [ ] Re-apply configuration using `make provision`
- [ ] Test the build process on a clean VM

### 6. Optional improvements

- [ ] Add verification for official minisign signatures
- [ ] Manage stable, updatable release URLs and checksums
- [ ] Implement CI (e.g., using ShellCheck)
- [ ] Automate generation and distribution of VM images (evaluate tools such as void-mklive or Packer)

## Design notes

- Identify VMs by `VM_NAME` rather than a separately persisted UUID state file; `create-vm.applescript` skips creation if a VM with the same name already exists.
- `host/install.sh` checks whether the VM still has a removable ISO drive attached and exits early (`Already installed`) if it has already been ejected.
- `guest/install.sh` checks that the target disk has no partitions, mounts, or filesystem signatures and requires explicit interactive confirmation before wiping it.
- SSH port forwarding is bound to `127.0.0.1` only; the installed system enforces public-key-only authentication (`PermitRootLogin no`, `PasswordAuthentication no`).
- `destroy` deletes a stopped VM and its data after a confirmation step.
    - `clean` removes the cache and is separate from the deletion of a VM.
- ISO files are downloaded to a temporary file and moved to the cache once verification is successful.
- Currently, verification is performed by checking against a fixed official checksum value; verification of Minisign signatures is not yet implemented.
    - Updates to the `current` version may result in the fixed file becoming unavailable.
- Given the rolling-release nature, the reproducibility of the configuration and the exact reproducibility of package versions are treated as separate issues.
- Start by implementing using only Shell, AppleScript, and Make, and consider additional tools only when the need arises.

## References

- [Void Linux Downloads](https://voidlinux.org/download/)
- [Void Linux Handbook: Installation and image verification](https://docs.voidlinux.org/installation/)
- [Void Linux Handbook: Installation via chroot](https://docs.voidlinux.org/installation/guides/chroot.html)
- [Void Linux Handbook: runit](https://docs.voidlinux.org/config/services/)
- [UTM Scripting Cheat Sheet](https://docs.getutm.app/scripting/cheat-sheet/)
- [UTM Scripting Reference](https://docs.getutm.app/scripting/reference/)
- [void-mklive](https://github.com/void-linux/void-mklive)
