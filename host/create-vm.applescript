on run argv
    if (count of argv) is not 6 then
        error "Usage: create-vm.applescript <name> <iso> <cpu> <memory-mib> <disk-mib> <ssh-port>"
    end if

    set vmName to item 1 of argv
    set isoPath to item 2 of argv
    set vmCPU to (item 3 of argv) as integer
    set vmMemory to (item 4 of argv) as integer
    set vmDisk to (item 5 of argv) as integer
    set sshPort to (item 6 of argv) as integer

    set isoFile to (POSIX file isoPath) as alias

    tell application "UTM"
        if vmName is in (name of every virtual machine) then
            return "VM already exists: " & vmName
        end if

        set vm to make new virtual machine with properties {¬
            backend:qemu, ¬
            configuration:{¬
                name:vmName, ¬
                architecture:"aarch64", ¬
                hypervisor:true, ¬
                uefi:true, ¬
                cpu cores:vmCPU, ¬
                memory:vmMemory, ¬
                displays:{{hardware:"virtio-gpu-pci"}}, ¬
                drives:{¬
                    {removable:true, source:isoFile}, ¬
                    {interface:VirtIO, guest size:vmDisk} ¬
                }, ¬
                network interfaces:{¬
                    {mode:emulated, ¬
                        port forwards:{¬
                            {host address:"127.0.0.1", ¬
                                host port:sshPort, ¬
                                guest port:22} ¬
                        } ¬
                    } ¬
                } ¬
            } ¬
        }

        return "VM created: " & vmName
    end tell
end run
