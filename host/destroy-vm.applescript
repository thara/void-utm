on run argv
    if (count of argv) is not 1 then
        error "Usage: destroy-vm.applescript <vm-id>"
    end if

    set vmID to item 1 of argv

    tell application "UTM"
        set vm to virtual machine id vmID

        if status of vm is not stopped then
            error "VM must be stopped before deletion"
        end if

        delete vm
    end tell
end run
