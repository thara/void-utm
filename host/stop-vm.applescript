on run argv
    set vmName to item 1 of argv

    tell application "UTM"
        set vm to virtual machine named vmName

        if status of vm is not stopped then
            stop vm
        end if
    end tell
end run
