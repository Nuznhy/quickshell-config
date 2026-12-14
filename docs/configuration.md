# Configuration

[Home](../README.md) · [Installation](installation.md) · [Application themes](application-themes.md)

Open Settings from the bar or run:

```sh
quickshell ipc -p ~/.config/quickshell call settings open
```

The same IPC target accepts `close` and `toggle`.

To open bar popups from the keyboard, add [Hyprland bindings](../integrations/hyprland/popups.lua)
for the widgets you use. Each toggles on the focused monitor's bar and takes
keyboard focus; widget names are the ids in [BarLayoutData.js](../config/BarLayoutData.js).

```sh
quickshell ipc -p ~/.config/quickshell call bar toggle clipboard
```

The command returns `false` for hidden widgets and widgets without a popup.

## Settings

- **Appearance:** choose a UI kit, palette, light/dark mode, [fonts](#fonts), and settings icon.
  Enable **Reduce motion** to make transitions immediate and loading indicators
  still across all kits, including workspace icons, popups, and wallpapers.
- **Bar & widgets:** arrange visible widgets by dragging or using Earlier, Later,
  and Move to. Hidden widgets retain their saved positions. Click the cog for
  feature settings; use Style & displays for geometry, hover effects, and monitors.
  The preview stays visible and highlights the selected widget.
  Under **Style & displays → Button effects**, start with Classic, Soft highlight,
  Underline, or Bold, then customize line animation and placement, thickness,
  length, background shape, hover/active colors, opacity, and enter/leave timing.
  Theme colors follow the palette; custom colors accept `#rrggbb`. Hold the preview
  in Hover, Active, or Focus while editing. Changes apply to all bars and save
  automatically; Reset button effects supports Undo reset. Reduce motion makes
  effects immediate while preserving these preferences.
- **Application themes:** manage theme syncing for apps and Hyprland.
- **Wallpapers:** choose images per monitor, with shared or separate light/dark images,
  from a local folder or [Wallhaven](#wallhaven).
- **Lock screen:** configure Hyprlock theme syncing, background, and optional ASCII art.
- **Notifications:** configure per-app muting, scheduled quiet hours, and urgent
  notification exceptions. The notification center's gear opens the same page.
- **Diagnostics:** inspect service errors, availability, last successful reads,
  and installed optional dependencies. Refresh individual checks or use **Refresh
  checks**. Checks do not repeat device or power actions. Dependency discovery
  runs only when the page opens or you request it; it does not install software.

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
The audio widget follows PipeWire directly and recovers when the server reconnects.
The privacy indicator appears only while an application records from a microphone,
uses a camera through PipeWire, or captures the screen; hover it for the
application names. Cameras opened directly, without PipeWire, are not detected.
With multiple media players open, use the selector in the media popup. The bar
and playback controls follow your choice until that player closes.
The layout widget shows the active xkb layout code, such as `US` or `DE`, and
updates on layout switches. If you pin a keyboard with `keyboardName`, it shows
`--` while that device is disconnected; plugged-in keyboards appear within
`keyboardInterval`.
UI kit authoring is covered in [UI kits](ui-kits.md).

The quick settings panel includes Night Shift, theme mode, DND, keep awake,
power profiles where the firmware exposes them, and system information. Keep
awake stops idle dimming, locking, and suspend while a bar is shown, colors the
settings icon as a warning, and turns off when the shell restarts. Hardware features depend on the device and its drivers. Battery
charge limits and firmware power profiles may require polkit authorization;
limits can reset after reboot.

## Fonts

Appearance → Text & icon has independent desktop UI, monospace, and bar fonts.
Desktop and monospace sizes use points; bar text uses pixels. Search the font
pickers to select an installed family. No desktop fonts are changed until selected.

The desktop choice updates shell menus and settings, GTK 3/4, GNOME desktop
preferences, KDE/Qt font preferences, and Fontconfig's `sans-serif` default.
An explicit desktop choice takes precedence over the UI kit's font. Monospace
updates the desktop/Qt fixed font, Fontconfig's `monospace` default, and existing
Ghostty and Foot configs. Terminal editors inherit their terminal's font;
applications with explicit font overrides need their own settings changed.
The bar font and icon glyphs remain independent.

These are per-user defaults. The Qt platform/portal selection is preserved;
Qt app support depends on its platform integration. Reopen apps after changes.
Each desktop/monospace **Reset** restores values saved before the first change,
preserving unrelated settings and reporting conflicts with manual font edits.
Font recovery shares the application-theme journal and lock, so font changes
work independently of color-theme opt-ins.

## Water cooler

With `liquidctl` installed, enable **Water cooler** under Settings → Bar & widgets
→ Hidden widgets. It is disabled by default; removing liquidctl hides it while
preserving its saved position. The bar shows liquid temperature with the same
bottom level indicator as PC monitoring. Open the popup
to select a device and see its reported sensors. Readings refresh every five
seconds while the widget is enabled, without interrupting edits or rebuilding
the panel. Refresh also discovers connected devices. The chart at the bottom
shows ten minutes of temperature history for the selected device, with gaps
when readings are unavailable. Switching devices starts a new history.

Manual controls support Kraken X3 pumps, Kraken Z3 pump/fan channels, and Kraken
2023 standard pump/fan channels. Other liquidctl devices provide read-only status.
Set a requested percentage, then click **Apply** for that channel. Pump duty is
20–100%; fan duty is 0–100%. Reported duty remains visible separately.
Applying a fixed duty replaces that channel's current cooling profile.

Device selection lasts for the shell session. Speeds are never saved or reapplied
on startup/reconnect, and opening the popup does not change cooling settings.
Disconnected devices remain selected until reconnected or explicitly changed;
errors clear stale readings and disable controls. See [device access setup](installation.md#session-setup).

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

The clock reserves a fixed width for the time and date, adapting to the bar font,
text size, and orientation without moving neighboring widgets as digits change.
The date has its own fixed position beside the time.

Install the [optional calendar packages](installation.md#arch-linux-packages).
In Settings → Bar & widgets → Clock, click the cog to add up to eight named private
HTTPS iCalendar (`.ics`) feeds. Enable or disable them individually; Edit can rename
a calendar or replace its address. The clock popup combines enabled calendars in
**Selected day** and **Upcoming** views. Upcoming covers the next fourteen days.
Changing months moves the selection to the same day, or the last day of a shorter month.

Enable **Show next meeting on the bar** for a countdown and hover details, or
**Meeting reminders** for a notification 1, 5, 10, 15, 30, or 60 minutes before
timed events. Both options default to off. Either keeps a shared agenda updated
every five minutes while the popup is closed, even if the clock widget is hidden.
Turning off both returns to fetching only while viewing the calendar. All-day
events and events marked free do not trigger reminders. Past meetings are not
replayed after sleep or restart; duplicate occurrences across feeds are reminded
once. Reminders follow [notification rules](#notifications), including DND,
quiet hours, and muting **Calendar reminders**.

Each address is stored separately in the session's Secret Service keyring, with
no plaintext fallback, and passed through stdin. Treat it as a password: anyone
with the URL can read the feed. Feed labels and options live in `calendar-feed.json`;
fetched events stay in memory. `calendar-reminders.json` stores delivery identifiers
and times to prevent repeated reminders after restart. Delivered reminder text
is kept in notification history. Remove a feed from Clock settings when no longer
needed; revoking its address is managed by its provider.

## Notifications

Quickshell must be the only notification daemon on the session bus. For
Noctalia, use the provided [notification configuration](../integrations/noctalia-notifications.toml)
to disable its daemon.

The notification center groups history into application stacks, newest first.
Click a stack (or press Enter or Space while focused) to expand it; **Show less**
collapses it. Search matches app names, titles, and messages and expands matching
groups. Each group has **Mute / Unmute** and **Clear** controls. Clearing a group
removes all of that app's history, including entries hidden by a search.

In **Settings → Notifications**, schedule quiet hours using local 24-hour times
and selected starting days. Overnight schedules extend into the next morning;
equal times mean a full 24 hours. Manual DND remains independent of the schedule.
**Allow urgent notifications** lets app-marked critical notifications bypass
both DND and quiet hours. Muted apps always stay silent. Suppressed notifications
remain in history and are never replayed when quiet mode ends.

History, DND, and notification rules survive restarts. Notification text is stored locally in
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

Display status refreshes on monitor/configuration events, with a one-minute idle
fallback. Failed reads and pending TV confirmations or transitions use five-second
checks. Refresh requests during an operation are combined into one follow-up read.

Preferences are stored in Quickshell's per-shell XDG state directory, normally
`~/.local/state/quickshell/by-shell/<shell-id>/`. This includes theme, bar layout,
workspace appearance, monitoring, calendar preferences, and quick controls.
Application-theme backups live in `app-themes/` there; keep them for restoration.

For lock and sleep setup, see [Installation](installation.md#session-setup).
