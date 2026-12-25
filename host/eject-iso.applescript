on run argv
    set vmName to item 1 of argv

    tell application "UTM"
        set vm to virtual machine named vmName

        if status of vm is not stopped then
            error "VM must be stopped"
        end if

        set cfg to configuration of vm
        set remainingDrives to {}

        repeat with d in (drives of cfg)
            if not (removable of d) then
                set end of remainingDrives to contents of d
            end if
        end repeat

        update configuration of vm with {drives:remainingDrives}
    end tell
end run
