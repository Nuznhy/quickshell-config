# Configuration

[Home](../README.md) · [Installation](installation.md) · [Application themes](application-themes.md)

Open Settings from the bar or run:

```sh
quickshell ipc -p ~/.config/quickshell call settings open
```

The same IPC target accepts `close` and `toggle`.

## Settings

- **Appearance:** choose a UI kit, palette, light/dark mode, font, and settings icon.
- **Bar & widgets:** arrange visible widgets by dragging or using Earlier, Later,
  and Move to. Hidden widgets retain their saved positions. Click the cog for
  feature settings; use Style & displays for geometry, hover effects, and monitors.
  The preview stays visible and highlights the selected widget.
- **Application themes:** manage theme syncing for apps and Hyprland.
- **Wallpapers:** choose images per monitor, with shared or separate light/dark images,
  from a local folder or [Wallhaven](#wallhaven).
- **Lock screen:** configure Hyprlock theme syncing, background, and optional ASCII art.

Right-click a local image, Wallhaven result, or current monitor wallpaper to open
a larger preview of the whole image. Previewing does not apply it. Close with
Escape, the close button, or a click outside; Shift+F10 also opens a focused image.

Use **Ctrl+F** to search settings, then Enter to open a result. The sidebar becomes
a page selector in narrow windows. Sliders also accept typed values with units.
Layout edits have Undo; bar style, widget styling, and text/icon resets have Undo reset.
The footer reports appearance/layout saves and offers a retry when saving fails.
Feature panels show their own service errors.

Changes apply across screens and save automatically. Device names, command
choices, and polling defaults live in [config/Settings.qml](../config/Settings.qml).
The audio widget listens for PulseAudio changes and refreshes when it reconnects.
With multiple media players open, use the selector in the media popup. The bar
and playback controls follow your choice until that player closes.
If you pin a keyboard with `keyboardName`, the layout widget shows `--` while
that device is disconnected.
UI kit authoring is covered in [UI kits](ui-kits.md).

The quick settings panel includes Night Shift, theme mode, DND, and system
information. Hardware features depend on the device and its drivers. Battery
charge limits and firmware power profiles may require polkit authorization;
limits can reset after reboot.

## Volume and brightness indicators

External changes to speaker volume/mute, microphone mute, and brightness show a
brief indicator at the bottom center of the focused monitor. Changes made through
the shell's own controls do not show duplicate feedback. Indicators follow the
selected UI kit, clear the bar, accept no input, and disappear after 1.5 seconds.

Built-in brightness is watched locally. External monitors use DDC/CI for
startup and device discovery, panel refreshes (every 15 seconds while open),
and brightness adjustments. There is no background DDC polling while the panel
is closed, so monitor-button changes are picked up on the next refresh.
Startup, device changes, and recovery from unavailable controls establish state
silently.

To make brightness keys control the focused monitor (including DDC/CI displays),
replace existing brightness bindings with the [Hyprland bindings](../integrations/hyprland/brightness.lua).
The shell must be running. These bindings change brightness by five percentage
points and show confirmed feedback; slider adjustments remain silent.

```sh
quickshell ipc -p ~/.config/quickshell call brightness adjust 5
quickshell ipc -p ~/.config/quickshell call brightness adjust -- -5
quickshell ipc -p ~/.config/quickshell call brightness status
```

Unsupported monitors are left unchanged; the command returns `false`.

## Clipboard history

Click the Clipboard bar icon to search history, filter text/images, pin entries,
or pause collection. Selecting an entry copies it and closes the popup; paste
normally in the destination application. Search covers full copied text, including
content beyond the visible preview. Older history is indexed in the background;
image search covers format and dimensions, without OCR.

History uses the existing cliphist database and retention settings. Pins keep
separate copies so they survive history eviction. **Clear history** preserves pins
and the current clipboard. **Delete** on a pin removes its saved copy and matching
history entries; unpinning returns content to recent history.

Pins and pause state live in `$XDG_STATE_HOME/quickshell/clipboard/` (normally
`~/.local/state/quickshell/clipboard/`), shared with the session collectors. Files
are private to your user; content is stored unencrypted, like cliphist history.
Preview files are temporary and removed when the popup closes or its helper exits.

Pause persists until you resume, including across logins. Browsing and copying
existing entries remain available while paused. Resuming collects future changes;
it does not save the last item copied during pause. This requires the
[pause-aware collector setup](installation.md#session-setup); legacy direct
`cliphist store` collectors bypass the pause control. Sensitive clipboard selections
are not recorded when the source provides that hint.

## Wallhaven

In Settings → Wallpapers, switch the gallery to **Wallhaven** to search
wallhaven.cc by keyword, category, purity, and sorting, optionally limited to
at least the target monitor's resolution. Nothing is requested until the tab is
opened. Choosing a result downloads it to `~/Pictures/Wallhaven/` and applies it
like a local image.

An API key (wallhaven.cc → Settings → Account) and username, entered under the
account button, unlock NSFW results and your collections. Filters, username, and
the key are saved in `wallhaven.json` in the shell state folder; the key is sent
only in a request header. Switching accounts clears the previous collection
selection. Clear both fields and save to remove the account.

## Calendar

Install the [optional calendar packages](installation.md#arch-linux-packages).
In Settings → Bar & widgets → Clock, click the cog to save a private HTTPS iCalendar
(`.ics`) URL and enable the feed. The clock popup shows events for the selected day.
Changing months moves the selection to the same day, or the last day of a shorter month.

The URL is stored in the session's Secret Service keyring, with no plaintext
fallback. Treat it as a password: anyone with the URL can read the feed. The URL
is passed through stdin; events stay in memory and are fetched only while the
calendar is active. Remove the feed from Clock settings when it is no longer needed.

## Notifications

Quickshell must be the only notification daemon on the session bus. For
Noctalia, use the provided [notification configuration](../integrations/noctalia-notifications.toml)
to disable its daemon.

History and DND survive restarts. Notification text is stored locally in
`notifications.json`; transient notifications are not saved.
Toasts appear at the top right of the focused screen, clear of its visible bar.

```sh
quickshell ipc -p ~/.config/quickshell call notifications toggleDnd
quickshell ipc -p ~/.config/quickshell call notifications status
quickshell ipc -p ~/.config/quickshell call notifications clear
```

## Power menu

The Power widget offers Lock, Sleep, Restart, and Shut down with descriptions.
Restart and shutdown open a confirmation; Cancel is focused first. Use the arrow
keys to choose an action, Enter to select it, and Escape to go back or close.

Progress stays visible while a request runs. Closing the menu leaves that request
running; every monitor shares its state and ignores duplicate requests. Failures
show a warning on the bar and details in the menu, with Dismiss and Try again.
Retrying restart or shutdown requires confirmation again.

Sleep requests a lock before suspending through the existing Hypridle/logind flow.
See [session setup](installation.md#session-setup) for lock and sleep dependencies.

## Saved state

The Desktop / TV widget uses Hyprland's `config.monitors` controller. The controller
remembers the confirmed layout and desktop workspace placement across config
reloads in the same Hyprland session. A new login starts on Desktop. TV switches
still require confirmation; reloading before confirmation restores Desktop.
Session state lives in `$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/desktop-tv-state`.

Preferences are stored in Quickshell's per-shell XDG state directory, normally
`~/.local/state/quickshell/by-shell/<shell-id>/`. This includes theme, bar layout,
workspace appearance, monitoring, calendar preferences, and quick controls.
Application-theme backups live in `app-themes/` there; keep them for restoration.

For lock and sleep setup, see [Installation](installation.md#session-setup).
