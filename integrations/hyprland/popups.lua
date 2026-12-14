-- Add bindings for the bar popups you use; each toggles on the focused monitor.
local popup = "quickshell ipc -p ~/.config/quickshell call bar toggle "
hl.bind("SUPER + SHIFT + V", hl.dsp.exec_cmd(popup .. "clipboard"))
hl.bind("SUPER + N", hl.dsp.exec_cmd(popup .. "notifications"))
hl.bind("SUPER + escape", hl.dsp.exec_cmd(popup .. "power"))
