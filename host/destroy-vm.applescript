on run argv
    set vmName to item 1 of argv

    tell application "UTM"
        set vm to virtual machine named vmName

        if status of vm is not stopped then
            error "VM must be stopped before deletion"
        end if

        delete vm
    end tell
end run
