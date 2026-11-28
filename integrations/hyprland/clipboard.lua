-- Replace the existing cliphist collectors with these pause-aware collectors.
-- Keep wl-clip-persist if it is already part of the session.
hl.exec_cmd("wl-paste --type text --watch python3 ~/.config/quickshell/scripts/clipboard/clipboard.py collect")
hl.exec_cmd("wl-paste --type image --watch python3 ~/.config/quickshell/scripts/clipboard/clipboard.py collect")
