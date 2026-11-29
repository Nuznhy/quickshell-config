# Application themes

[Home](../README.md) · [Configuration](configuration.md) · [Installation](installation.md)

In Settings → Application themes, enable the applications that
should follow the shell palette. Integrations start disabled. Disable a target
to restore its previous theme; use its status details for setup errors and retry.
Changing the UI kit regenerates enabled targets using the palette with that
kit's color overrides. Optional kit palettes are selected under Colors; switching
kits preserves your selection. Gallery previews do not apply app themes. Neovim's
vivid wallpaper option remains specific to Neovim.

## Supported integrations

| Targets | Requirements and behavior |
| --- | --- |
| GTK 3 / 4 | `adw-gtk-theme`, `gsettings-desktop-schemas`, `glib2`, `dconf`; generated CSS and theme preferences |
| Qt / KDE | Existing KDE platform integration or `qt5ct` / `qt6ct`; generated application palettes |
| Rofi, Ghostty, Foot, Yazi, btop | Existing application configuration; generated native themes |
| Hyprland colors and appearance | Separate switches for palette and bar-derived geometry; reloads Hyprland |
| Hyprtoolkit | Existing `hypr/hyprtoolkit.conf` |
| Hyprlock | Existing lock setup; follows the selected lock-screen background and palette |
| Spotify | Initialized Spicetify installation with write access |
| Discord | Existing Vencord or Vesktop installation |
| Zen Browser | Existing profile with `toolkit.legacyUserProfileCustomizations.stylesheets` enabled |
| tmux | `tmux` and the bundled [theme integration](../integrations/tmux/theme.conf) |
| Herdr | `herdr` and an existing `herdr/config.toml`; custom palette and live reload of local sessions |
| Powerlevel10k | `zsh` and an existing `.p10k.zsh` loaded by the shell |
| Neovim | `nvim` and a standard `nvim/init.lua`; generated colorscheme and reload helper |
| Codex CLI | `codex` and an existing `$CODEX_HOME` (defaults to `~/.codex`); generated TextMate theme |
| Claude Code CLI | `claude` and an existing `$CLAUDE_CONFIG_DIR` (defaults to `~/.claude`); generated custom theme |

Applications may need reopening after a theme change. Toolkit integrations can
adjust session theme settings; log out and back in after initial setup if needed.
An explicit `xdgdesktopportal` Qt platform setting is preserved. Palette files
are generated for the detected Qt backend; support for custom colors depends
on the application's platform integration.
The shell does not install applications, client modifications, or plugins.

For tmux, install the bundled file as `~/.config/tmux/theme.conf` and source it
from `tmux.conf` after other theme settings. Integrated servers update live.
Herdr reloads its default and named local sessions without restarting panes.
The integration respects `HERDR_CONFIG_PATH` and temporarily disables Herdr's
terminal-driven theme switching so colors follow the shell. Disabling it restores
the previous theme, custom colors, and accent. See Herdr's
[configuration reference](https://herdr.dev/tui/docs/configuration/#theme).
For Neovim, restart once after enabling; later updates load on focus or
`:QuickshellThemeReload`. Zen and Codex CLI need restarting to load changed colors.
Claude Code uses a generated `themes/quickshell-config.json` and sets only the
`theme` preference in its user `settings.json`. Restart once after enabling;
later palette changes reload live. Project or managed theme settings can override
the user preference. See Claude Code's [custom theme reference](https://code.claude.com/docs/en/terminal-config#create-a-custom-theme).

## Restoration

Operation records and backups live in `app-themes/` under the shell's
[state directory](configuration.md#saved-state). Keep this directory if you
want to restore earlier settings.

Manual changes to managed values are preserved and reported as conflicts.
GTK marks disabled theme overrides in shell and Hyprland startup files so
disabling the integration restores each assignment in its original position.
If an older backup cannot establish that position, the status identifies the
backup for manual recovery.
A failed target can be retried without blocking other applications. Avoid
running multiple theme generators against the same application's configuration.
Spicetify's INI spacing changes are accepted when managed values are unchanged;
its command errors remain visible in status details. Neovim's loader resolves
its colors through `stdpath('config')` so it remains portable with dotfiles.

Inspect status or retry a target from a terminal:

```sh
quickshell ipc -p ~/.config/quickshell call appThemes status
quickshell ipc -p ~/.config/quickshell call appThemes retry spotify
quickshell ipc -p ~/.config/quickshell call appThemes refresh
```

Implementation: [AppTheming.qml](../services/appearance/AppTheming.qml),
[app-themes.py](../scripts/appearance/app-themes.py), and
[app_theme_formats.py](../scripts/appearance/app_theme_formats.py).
