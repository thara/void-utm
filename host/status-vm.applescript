on run argv
    set vmName to item 1 of argv

    tell application "UTM"
        set vm to virtual machine named vmName
        return (status of vm) as text
    end tell
end run
