on run argv
    set vmID to item 1 of argv

    tell application "UTM"
        set vm to virtual machine id vmID
        return (status of vm) as text
    end tell
end run
