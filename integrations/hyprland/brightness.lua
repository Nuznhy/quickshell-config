-- Replace existing brightness bindings with these focused-monitor controls.
local brightness = "quickshell ipc -p ~/.config/quickshell call brightness adjust "
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(brightness .. "5"),
    { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(brightness .. "-- -5"),
    { locked = true, repeating = true })
