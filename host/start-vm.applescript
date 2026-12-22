on run argv
    set vmID to item 1 of argv

    tell application "UTM"
        set vm to virtual machine id vmID

        if status of vm is stopped then
            start vm
        end if
    end tell
end run
