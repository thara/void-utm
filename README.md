# void-utm

A tool for creating reproducible Void Linux (aarch64 / glibc) virtual machines in UTM on Apple Silicon Mac.

Ultimately, the goal is to enable the entire process—from a clean environment to VM creation, OS installation, establishing an SSH connection, and setting up the development environment—to be executed via a Makefile.

> At present, functionality has been verified up to the creation and startup of the VM. The installation of Void Linux and SSH connectivity have not yet been implemented or verified.

## Prerequisites

- Apple Silicon Mac
- [UTM](https://mac.getutm.app/) (Allow operations via AppleScript)
- make, curl, shasum, osascript

## Quick start

```sh
make download
make create
make start
```

To change VM settings:

```sh
make create \
    VM_NAME=void-dev \
    VM_CPU=8 \
    VM_MEMORY_MIB=8192 \
    VM_DISK_MIB=65536

make start
```

Since `make create` depends on `make download`, it will automatically fetch the ISO if it is not already present.

At this stage, the OS will not be installed on the virtual disk when the VM is started.   
Verify that the system boots from the Live ISO, then proceed with the setup as described later.

## Commands

| Command          | Description                                   | Status               |
| ---------------- | --------------------------------------------- | -------------------- |
| `make download`  | Download ISO and perform SHA-256 verification | Implemented          |
| `make create`    | Create VM and save UUID                       | Verified             |
| `make start`     | Start VM                                      | Verified             |
| `make stop`      | Stop VM                                       | Planned (unverified) |
| `make status`    | Check VM status                               | Planned (unverified) |
| `make destroy`   | Delete VM and data                            | Planned (unverified) |
| `make clean`     | Remove ISO cache                              | Planned (unverified) |
| `make console`   | Connect to guest console                      | TODO                 |
| `make install`   | Install OS onto virtual disk                  | TODO                 |
| `make ssh`       | SSH into installed OS                         | TODO                 |
| `make provision` | Set up development environment                | TODO                 |

## Configuration

| Variable        | Default                        |
| --------------- | ------------------------------ |
| `VM_NAME`       | `void-linux`                   |
| `VM_CPU`        | `4`                            |
| `VM_MEMORY_MIB` | `4096`                         |
| `VM_DISK_MIB`   | `32768`                        |
| `VOID_RELEASE`  | `20250202`                     |
| `ISO_PATH`      | `.cache/void-live-aarch64.iso` |

The setup assumes a VM running on ARM64 using QEMU + HVF and UEFI, with Void Linux (aarch64, glibc base) as the guest OS. 

A GUI is not required.

## Repository layout

A structure that includes existing implementation proposals as well as files planned for future addition.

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
│   ├── console.sh              # TODO
│   ├── install.sh              # TODO
│   └── ssh.sh                  # TODO
├── guest/
│   ├── install.sh              # TODO
│   └── provision.sh            # TODO
├── config/
│   ├── packages.txt            # TODO
│   └── services.txt            # TODO
├── .cache/                     # ignored
│   └── void-live-aarch64.iso
└── .state/                     # ignored
    └── vm-id
```

Do not include `.cache/`, `.state/`, or private keys in Git. 

Keep the OS installation separate from the configuration of the user environment.

## Roadmap

### 1. VM lifecycle

- [x] Download ISO and verify using a fixed SHA-256 hash
- [x] Create VM using UTM AppleScript
- [x] Save VM UUID to local state
- [x] Start VM
- [ ] Verify `status`, `stop`, `destroy`, and `clean` commands
- [ ] Handle scenarios involving VMs with duplicate names, stale state, or failures to save state after VM creation
- [ ] Automate console connection

### 2. Live ISO boot (TODO)

- [ ] Verify that the GRUB menu and the Live Linux login screen appear in UTM
- [ ] Add a display or serial console to the VM configuration if necessary
- [ ] Log in to the Live environment
- [ ] Verify ARM64, UEFI, virtual disk, and network functionality


The default credentials for the Live ISO are `root` / `voidlinux`. 

This password is not carried over to the user account created after installation.

Run the following commands within the guest system.

```sh
uname -m
ls /sys/firmware/efi
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS
ip addr
ip route
```

Since the name of a virtual disk may vary depending on the UTM device configuration, do not hardcode values ​​such as `/dev/vda`.

### 3. OS installation

Since the aarch64 version of the Live ISO does not support `void-installer`, follow the official chroot installation procedure.

- [ ] Successfully complete an installation manually
- [ ] Verify the size, type, and mount status of the target disk
- [ ] Create a GPT, an EFI System Partition (FAT32, 1 GiB), and a root partition (ext4)
- [ ] Mount the partitions to `/mnt` and `/mnt/boot/efi`
- [ ] Import trusted XBPS keys, then install `base-system` and `linux`
- [ ] Generate an `fstab` file using UUIDs
- [ ] Configure the hostname, locale, timezone, and user account within the chroot environment
- [ ] Enable DHCP and SSH services
- [ ] Install `grub-arm64-efi`, and configure UEFI booting and `initramfs`
- [ ] Remove the ISO and verify that the system boots from the virtual disk
- [ ] Consolidate the steps into `guest/install.sh` and establish a method to execute it from the host side

Disk initialization is a destructive operation. Verify that the target VM disk is empty; do not perform initialization unless explicitly requested. 

Do not use the `install` process as a means to re-apply configurations to an existing system.

### 4. SSH

- [ ] Establish a connection path from the Mac to the guest (via a shared network or port forwarding restricted to `localhost`)
- [ ] Register an SSH public key for the guest use
- [ ] Provide a method to verify the SSH host key
- [ ] Disable SSH root login and password-based authentication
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

- Use the UUID assigned at the time of creation—rather than the name—to identify VMs.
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
