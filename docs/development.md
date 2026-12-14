# Development

[Home](../README.md) · [Code style](code-style.md) · [UI kits](ui-kits.md) · [Repository rules](../AGENTS.md)

## Architecture

Keep related features together across UI, services, scripts, and tests:

```text
modules/network/     Network panels and controls
services/network/    Shared network state and actions
scripts/network/     Runtime command helpers
tests/runners/       Feature test entry points and fixture support
```

`modules/bar/` owns bar composition and `widgets/` contains its triggers.
`modules/settings/` composes settings pages; feature-specific settings stay with
their feature. Shared controls belong in `components/ui/`, popup mechanics in
`components/popup/`, and other reusable adapters in `components/shared/`.

Dependencies flow from entry points to modules, then services, configuration,
and shared controls. Services, configuration, and shared controls must not
import feature UI.
Keep state and polling in services so screens share one instance.

Always use shell-root imports:

```qml
import qs.config
import qs.components.ui as UI
import qs.services.audio
import qs.config as ConfigScripts
```

Each module owns its `qmldir`, including singleton and JavaScript exports.
For example, palette data is available as `ConfigScripts.Palettes`. Resolve
runtime helpers with `Quickshell.shellPath("scripts/<feature>/<file>")`.
Keep runnable QML entry points at the repository root.

To add a bar widget, create it in `modules/bar/widgets/` and register it in
[BarLayoutData.js](../config/BarLayoutData.js). Follow the matching feature's
service and test patterns. A widget with a popup exposes `togglePopup()` on its
root, as `DropdownWidget` does, so `bar toggle <id>` can
[open it from the keyboard](configuration.md).

## Editor support

The root `.qmlls.ini` is managed by Quickshell. Start Quickshell to populate
it. The `.qml-imports/qs/` links additionally expose the complete source
modules, including `qmldir` files and JavaScript exports that the managed
editor tree omits. Pass this directory explicitly to the language server:

```sh
/usr/lib/qt6/bin/qmlls -I /path/to/quickshell/.qml-imports
```

Use the system Qt language server so its Qt and Quickshell modules match
the runtime. In Neovim, include the `-I` argument in the server command and
restart it with `:LspRestart`.

Resolve import errors before addressing `Unqualified access` diagnostics;
missing singleton imports can cause those warnings too. For remaining warnings,
qualify references to properties on other objects with their IDs (for example,
`root.value`).

## Checks

Run from the repository root:

```sh
python3 tests/runners/run-tests.py --list
python3 tests/runners/run-tests.py settings design-system
python3 tests/runners/run-tests.py --all
```

The companion runner runs `bash scripts/check.sh` once, then the selected suites,
and reports each result. With no suite names it runs all isolated suites; choose
`workspace-preview` explicitly for the live Hyprland smoke test. Use `--fail-fast`
to stop on a failed suite and `--timeout SECONDS` to change the per-command limit.
Individual feature runners and `bash scripts/check.sh` remain available.
To run the checks before every push:
`ln -s "$PWD/scripts/checks/pre-push" "$(git rev-parse --git-path hooks)/pre-push"`.

The `display` suite covers mirroring, Desktop / TV actions, idle helper activity,
event coalescing, and recovery. To measure helper launches in a twelve-second
isolated idle shell, run `python3 tests/display/test_polling.py --measure`.
The `diagnostics` suite checks dependency reports, retries, and the settings UI.
The `calendar` suite covers multiple feeds, recurrence and timezone handling,
agenda controls, background opt-in, and reminder delivery across restarts.

Font changes also use `python3 tests/runners/test-app-themes.py` for recovery
tests and `python3 tests/runners/test-system-fonts.py` for the real worker with
isolated desktop preferences.

Run the [test runner](../tests/runners/) for each changed feature. Backend tests
can also run directly, for example:

```sh
python3 -m unittest discover -s tests/battery -v
```

Checks enforce imports, module exports, QML syntax, and that no QML import is
unused. Qt tests use
`qmltestrunner`; native tests may need local IPC sockets or a private D-Bus
session. Tests use temporary state and mocked hardware. The workspace-preview
smoke test runs in a live Hyprland session.

Use [design_test_support.py](../tests/runners/design_test_support.py) to stage
fixtures at production paths. Avoid copying services or controls into a flat
test-only layout. Set `QMLFORMAT`, `QMLLINT`, or `QMLTESTRUNNER` if Qt tools live elsewhere.

Preview visuals with `quickshell --path gallery.qml`. Keep changes focused,
update related documentation and exports, and include relevant test results
when contributing.
