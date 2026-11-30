pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config as ConfigScripts
import qs.kits as KitScripts

Singleton {
    id: root

    readonly property var presets: generatedPalette ? ConfigScripts.Palettes.forKit(uiKit, preset).concat([
        {
            id: "wallpaper",
            name: "Wallpaper"
        }
    ]) : ConfigScripts.Palettes.forKit(uiKit, preset)
    property var generatedPalette: null
    property var generatedVividPalette: null
    property bool wallpaperNvimVivid: false
    readonly property var nvimPalette: preset === "wallpaper" && wallpaperNvimVivid && generatedVividPalette ? generatedVividPalette[mode] : palette
    property string wallpaperColorMonitor: ""
    property string wallpaperColorMethod: "dominant"
    property string wallpaperColorVariant: "tonal"
    property bool wallpaperColorAuto: false
    property string uiKit: "default"
    property string preset: "rose-pine"
    property string mode: "dark"
    property bool reducedMotion: false
    property int wallpaperTransitionStyle: 0
    onModeChanged: {
        // Pick one of six effects, excluding the previous effect. Shared by screens.
        wallpaperTransitionStyle = (wallpaperTransitionStyle + 1 + Math.floor(Math.random() * 5)) % 6;
    }
    property var widgetStyle: ConfigScripts.WidgetStyle.defaults()
    property real barOpacity: 1
    property int barTopMargin: 0
    property int barSideMargin: 0
    property int barRadius: 0
    property int fontSize: 20
    readonly property string defaultBarFontFamily: "JetBrainsMono Nerd Font"
    property string barFontFamily: defaultBarFontFamily
    property string systemFontFamily: ""
    property int systemFontSize: 11
    property string monospaceFontFamily: ""
    property int monospaceFontSize: 11
    property string barPosition: "top"
    readonly property bool verticalBar: barPosition === "left" || barPosition === "right"
    readonly property int sideBarWidth: Math.max(64, Math.ceil(fontSize * 2.5) + 16)
    property var disabledBarScreens: []
    property var wallpapers: ({})
    property bool separateWallpapers: false
    property var lightWallpapers: ({})
    property var darkWallpapers: ({})
    property string wallpaperFolder: ""
    property string lockBackgroundMode: "theme"
    property string lockBackgroundColor: "#191724"
    property bool lockAsciiEnabled: false
    property string lockAsciiText: ""
    property string lockBackgroundImage: ""
    readonly property var lockScreen: ({
            background: lockBackgroundMode,
            color: lockBackgroundColor,
            image: lockBackgroundImage,
            asciiEnabled: lockAsciiEnabled,
            asciiText: lockAsciiText
        })
    readonly property string defaultSettingsIcon: "󰒓"
    property string settingsIcon: defaultSettingsIcon
    property string settingsIconSource: ""
    readonly property var connectedScreens: Quickshell.screens
    readonly property var enabledBarScreens: {
        const names = connectedScreens.map(screen => screen.name);
        const enabled = names.filter(name => !disabledBarScreens.includes(name));
        // A monitor change must not leave the appearance controls inaccessible.
        return enabled.length ? enabled : names.slice(0, 1);
    }
    readonly property int maximumBarRadius: Math.floor(Settings.barHeight / 2)
    property bool retryingSave: false
    property bool saveQueued: false
    property bool writing: false
    property bool saved: false
    readonly property bool saving: appearanceSaveTimer.running || writing
    property var resetUndo: null
    property bool ready: false
    property string errorMessage: ""
    readonly property bool isDark: mode === "dark"
    readonly property var palette: preset === "wallpaper" && generatedPalette ? generatedPalette[mode] : ConfigScripts.Palettes.palette(preset, mode)

    function preview(id) {
        return id === "wallpaper" && generatedPalette ? generatedPalette[mode] : ConfigScripts.Palettes.palette(id, mode);
    }

    function selectUiKit(id) {
        if (!ready || !KitScripts.Registry.hasKit(id) || id === uiKit)
            return;
        uiKit = id;
        save();
    }

    function selectPreset(id) {
        if (!ready || (!ConfigScripts.Palettes.hasPreset(id) && !(id === "wallpaper" && generatedPalette)))
            return;
        preset = id;
        save();
    }

    function setWallpaperColorOption(key, value) {
        if (!ready)
            return;
        if (key === "monitor" && typeof value === "string")
            wallpaperColorMonitor = value;
        else if (key === "method" && ["dominant", "vibrant", "average", "muted", "dark", "light", "balanced"].includes(value))
            wallpaperColorMethod = value;
        else if (key === "variant" && ["neutral", "tonal", "vivid"].includes(value))
            wallpaperColorVariant = value;
        else if (key === "nvimVivid" && typeof value === "boolean")
            wallpaperNvimVivid = value;
        else if (key === "auto" && typeof value === "boolean")
            wallpaperColorAuto = value;
        else
            return;
        appearanceSaveTimer.restart();
    }

    function applyWallpaperPalette(value, vivid) {
        if (!ready || !ConfigScripts.WallpaperColors.valid(value))
            return false;
        generatedVividPalette = ConfigScripts.WallpaperColors.valid(vivid) ? vivid : null;
        generatedPalette = value;
        preset = "wallpaper";
        save();
        return true;
    }

    function selectMode(value) {
        if (!ready || (value !== "dark" && value !== "light"))
            return;
        mode = value;
        save();
    }

    function setReducedMotion(value) {
        if (!ready || typeof value !== "boolean")
            return;
        reducedMotion = value;
        save();
    }

    function resetSection(section) {
        const keys = section === "geometry" ? ["barPosition", "barOpacity", "barRadius", "barTopMargin", "barSideMargin"] : section === "typography" ? ["fontSize", "barFontFamily", "settingsIcon", "settingsIconSource"] : section === "widget-style" ? ["widgetStyle"] : [];
        if (!ready || !keys.length)
            return;
        const values = {};
        keys.forEach(key => values[key] = root[key]);
        resetUndo = values;
        if (section === "geometry") {
            barPosition = "top";
            barOpacity = 1;
            barRadius = 0;
            barTopMargin = 0;
            barSideMargin = 0;
        } else if (section === "typography") {
            fontSize = 20;
            barFontFamily = defaultBarFontFamily;
            settingsIcon = defaultSettingsIcon;
            settingsIconSource = "";
        } else {
            widgetStyle = ConfigScripts.WidgetStyle.defaults();
        }
        save();
    }
    function undoReset() {
        if (!resetUndo)
            return;
        const values = resetUndo;
        resetUndo = null;
        Object.keys(values).forEach(key => root[key] = values[key]);
        save();
    }

    function retryAfterReload() {
        if (!retryingSave)
            return false;
        retryingSave = false;
        writing = false;
        saveQueued = false;
        errorMessage = "";
        Qt.callLater(root.save);
        return true;
    }
    function save() {
        if (!ready)
            return;
        appearanceSaveTimer.stop();
        if (writing) {
            saveQueued = true;
            return;
        }
        // FileView caches failed writes too; reload before retrying identical data.
        if (errorMessage) {
            retryingSave = true;
            writing = true;
            stateFile.reload();
            return;
        }
        const serialized = JSON.stringify({
            uiKit: uiKit,
            preset: preset,
            mode: mode,
            reducedMotion: reducedMotion,
            barOpacity: barOpacity,
            barTopMargin: barTopMargin,
            barSideMargin: barSideMargin,
            barRadius: barRadius,
            widgetStyle: widgetStyle,
            disabledBarScreens: disabledBarScreens,
            fontSize: fontSize,
            barFontFamily: barFontFamily,
            systemFontFamily: systemFontFamily,
            systemFontSize: systemFontSize,
            monospaceFontFamily: monospaceFontFamily,
            monospaceFontSize: monospaceFontSize,
            barPosition: barPosition,
            wallpapers: wallpapers,
            wallpaperFolder: wallpaperFolder,
            lockScreen: lockScreen,
            wallpaperColors: {
                monitor: wallpaperColorMonitor,
                method: wallpaperColorMethod,
                variant: wallpaperColorVariant,
                auto: wallpaperColorAuto,
                palettes: generatedPalette,
                nvimVivid: wallpaperNvimVivid,
                vividPalettes: generatedVividPalette
            },
            separateWallpapers: separateWallpapers,
            lightWallpapers: lightWallpapers,
            darkWallpapers: darkWallpapers,
            settingsIcon: settingsIcon,
            settingsIconSource: settingsIconSource
        }, null, 2) + "\n";
        if (stateFile.text() === serialized) {
            saved = true;
            return;
        }
        writing = true;
        stateFile.setText(serialized);
    }

    function wallpaperMode(variant) {
        return ["shared", "light", "dark"].includes(variant) ? variant : separateWallpapers ? mode : "shared";
    }

    function wallpaperFor(name, variant) {
        const target = wallpaperMode(variant);
        const choices = target === "light" ? lightWallpapers : target === "dark" ? darkWallpapers : wallpapers;
        if (Object.prototype.hasOwnProperty.call(choices, name))
            return choices[name];
        return Object.prototype.hasOwnProperty.call(wallpapers, name) ? wallpapers[name] : "";
    }

    function setWallpaper(name, source, variant) {
        if (!ready || !name || typeof source !== "string" || (source !== "" && !source.startsWith("file:///")))
            return;
        const target = wallpaperMode(variant);
        const next = Object.assign({}, target === "light" ? lightWallpapers : target === "dark" ? darkWallpapers : wallpapers);
        // An explicit empty per-mode value must not inherit the shared image.
        if (source || target !== "shared")
            next[name] = source;
        else
            delete next[name];
        if (target === "light")
            lightWallpapers = next;
        else if (target === "dark")
            darkWallpapers = next;
        else
            wallpapers = next;
        appearanceSaveTimer.restart();
    }

    function setSeparateWallpapers(value) {
        if (!ready || typeof value !== "boolean")
            return;
        separateWallpapers = value;
        appearanceSaveTimer.restart();
    }

    function restoreWallpapers(value) {
        const restored = {};
        if (value && typeof value === "object" && !Array.isArray(value)) {
            for (const name of Object.keys(value)) {
                const source = value[name];
                if (name.length > 0 && typeof source === "string" && (source === "" || source.startsWith("file:///")))
                    restored[name] = source;
            }
        }
        return restored;
    }

    function setLockAscii(enabled, text) {
        if (!ready || typeof text !== "string")
            return;
        lockAsciiEnabled = enabled;
        lockAsciiText = text;
        appearanceSaveTimer.restart();
    }

    function setLockBackground(kind, value) {
        if (!ready)
            return;
        if (kind === "mode" && ["theme", "color", "image"].includes(value))
            lockBackgroundMode = value;
        else if (kind === "color" && typeof value === "string" && /^#[0-9a-fA-F]{6}$/.test(value))
            lockBackgroundColor = value.toLowerCase();
        else if (kind === "image" && typeof value === "string" && (value === "" || value.startsWith("file:///")))
            lockBackgroundImage = value;
        else
            return;
        appearanceSaveTimer.restart();
    }

    function setWallpaperFolder(source) {
        if (!ready || typeof source !== "string" || (source !== "" && !source.startsWith("file:///")))
            return;
        wallpaperFolder = source;
        appearanceSaveTimer.restart();
    }

    function setSettingsIcon(glyph, source) {
        if (!ready || typeof glyph !== "string" || typeof source !== "string" || (source !== "" && !source.startsWith("file:///")))
            return;
        settingsIcon = glyph.trim().slice(0, 16) || defaultSettingsIcon;
        settingsIconSource = source;
        appearanceSaveTimer.restart();
    }

    function setFontSize(value) {
        if (!ready || !Number.isFinite(value))
            return;
        fontSize = Math.round(Math.max(12, Math.min(28, value)));
        appearanceSaveTimer.restart();
    }

    function setBarFontFamily(value) {
        if (!ready || typeof value !== "string" || !value.trim() || value.length > 200)
            return;
        barFontFamily = value.trim();
        appearanceSaveTimer.restart();
    }

    function setSystemFont(kind, family, size) {
        if (!ready || !["system", "monospace"].includes(kind) || typeof family !== "string" || family.length > 200 || /[,\x00-\x1f\x7f]/.test(family) || !Number.isFinite(size))
            return;
        root[kind + "FontFamily"] = family.trim();
        root[kind + "FontSize"] = Math.round(Math.max(8, Math.min(24, size)));
        appearanceSaveTimer.restart();
    }

    function setBarPosition(value) {
        if (!ready || !["top", "left", "bottom", "right"].includes(value))
            return;
        barPosition = value;
        appearanceSaveTimer.restart();
    }

    function barEnabled(name) {
        return enabledBarScreens.includes(name);
    }

    function setBarEnabled(name, enabled) {
        if (!ready || !connectedScreens.some(screen => screen.name === name))
            return;
        if (!enabled && barEnabled(name) && enabledBarScreens.length <= 1)
            return;
        // Preserve a temporary fallback bar when another display is switched off.
        let disabled = disabledBarScreens.filter(item => !enabledBarScreens.includes(item));
        disabled = disabled.filter(item => item !== name);
        if (!enabled)
            disabled.push(name);
        disabledBarScreens = disabled;
        appearanceSaveTimer.restart();
    }

    function setWidgetStyle(name, value) {
        if (!ready || !Object.prototype.hasOwnProperty.call(ConfigScripts.WidgetStyle.defaults(), name))
            return;
        widgetStyle = ConfigScripts.WidgetStyle.normalize(Object.assign({}, widgetStyle, {
            [name]: value
        }));
        appearanceSaveTimer.restart();
    }

    function resetWidgetStyle() {
        if (!ready)
            return;
        resetSection("widget-style");
    }

    function applyWidgetStylePreset(id) {
        const next = ConfigScripts.WidgetStyle.preset(id);
        if (!ready || !next)
            return;
        widgetStyle = next;
        appearanceSaveTimer.restart();
    }

    function setBarOpacity(value) {
        if (!ready || !Number.isFinite(value))
            return;
        barOpacity = Math.round(Math.max(0.2, Math.min(1, value)) * 100) / 100;
        appearanceSaveTimer.restart();
    }

    function geometryValue(value, maximum) {
        return typeof value === "number" && Number.isFinite(value) ? Math.round(Math.max(0, Math.min(maximum, value))) : 0;
    }

    function setBarGeometry(name, value) {
        if (!ready || !Number.isFinite(value))
            return;
        if (name === "barTopMargin")
            barTopMargin = geometryValue(value, 40);
        else if (name === "barSideMargin")
            barSideMargin = geometryValue(value, 40);
        else if (name === "barRadius")
            barRadius = geometryValue(value, maximumBarRadius);
        else
            return;
        appearanceSaveTimer.restart();
    }

    Timer {
        id: appearanceSaveTimer
        interval: 250
        onTriggered: root.save()
    }

    FileView {
        id: stateFile
        path: Quickshell.statePath("theme.json")
        printErrors: false
        onLoaded: {
            if (root.retryAfterReload())
                return;
            if (root.ready)
                return;
            try {
                var saved = JSON.parse(text());
                if (!saved || typeof saved !== "object")
                    throw new Error("Invalid theme settings");
                root.reducedMotion = saved.reducedMotion === true;
                root.uiKit = KitScripts.Registry.normalize(saved.uiKit);
                const colors = saved.wallpaperColors || {};
                root.generatedPalette = ConfigScripts.WallpaperColors.valid(colors.palettes) ? colors.palettes : null;
                root.wallpaperColorMonitor = typeof colors.monitor === "string" ? colors.monitor : "";
                root.wallpaperColorMethod = ["dominant", "vibrant", "average", "muted", "dark", "light", "balanced"].includes(colors.method) ? colors.method : "dominant";
                root.wallpaperColorVariant = ["neutral", "tonal", "vivid"].includes(colors.variant) ? colors.variant : "tonal";
                root.wallpaperColorAuto = colors.auto === true;
                root.wallpaperNvimVivid = colors.nvimVivid === true;
                root.generatedVividPalette = ConfigScripts.WallpaperColors.valid(colors.vividPalettes) ? colors.vividPalettes : null;
                root.preset = saved.preset === "wallpaper" && root.generatedPalette ? "wallpaper" : ConfigScripts.Palettes.hasPreset(saved.preset) ? saved.preset : "rose-pine";
                root.mode = saved.mode === "light" ? "light" : "dark";
                root.fontSize = typeof saved.fontSize === "number" && Number.isFinite(saved.fontSize) ? Math.round(Math.max(12, Math.min(28, saved.fontSize))) : 20;
                root.barFontFamily = typeof saved.barFontFamily === "string" && saved.barFontFamily.trim() && saved.barFontFamily.length <= 200 ? saved.barFontFamily.trim() : root.defaultBarFontFamily;
                for (const kind of ["system", "monospace"]) {
                    const family = saved[kind + "FontFamily"];
                    const size = saved[kind + "FontSize"];
                    root[kind + "FontFamily"] = typeof family === "string" && family.length <= 200 && !/[,\x00-\x1f\x7f]/.test(family) ? family.trim() : "";
                    root[kind + "FontSize"] = Number.isFinite(size) ? Math.round(Math.max(8, Math.min(24, size))) : 11;
                }
                root.barPosition = ["top", "left", "bottom", "right"].includes(saved.barPosition) ? saved.barPosition : "top";
                root.barOpacity = typeof saved.barOpacity === "number" && Number.isFinite(saved.barOpacity) ? Math.max(0.2, Math.min(1, saved.barOpacity)) : 1;
                root.barTopMargin = root.geometryValue(saved.barTopMargin, 40);
                root.barSideMargin = root.geometryValue(saved.barSideMargin, 40);
                root.barRadius = root.geometryValue(saved.barRadius, root.maximumBarRadius);
                root.widgetStyle = ConfigScripts.WidgetStyle.normalize(saved.widgetStyle);
                root.disabledBarScreens = Array.isArray(saved.disabledBarScreens) ? [...new Set(saved.disabledBarScreens.filter(name => typeof name === "string" && name.length > 0))] : [];
                root.wallpapers = root.restoreWallpapers(saved.wallpapers);
                root.lightWallpapers = root.restoreWallpapers(saved.lightWallpapers);
                root.darkWallpapers = root.restoreWallpapers(saved.darkWallpapers);
                root.separateWallpapers = saved.separateWallpapers === true;
                const lock = saved.lockScreen || {};
                root.lockAsciiEnabled = lock.asciiEnabled === true;
                root.lockAsciiText = typeof lock.asciiText === "string" ? lock.asciiText : "";
                root.lockBackgroundMode = ["theme", "color", "image"].includes(lock.background) ? lock.background : "theme";
                root.lockBackgroundColor = typeof lock.color === "string" && /^#[0-9a-fA-F]{6}$/.test(lock.color) ? lock.color : "#191724";
                root.lockBackgroundImage = typeof lock.image === "string" && lock.image.startsWith("file:///") ? lock.image : "";
                root.wallpaperFolder = typeof saved.wallpaperFolder === "string" && saved.wallpaperFolder.startsWith("file:///") ? saved.wallpaperFolder : "";
                root.settingsIcon = typeof saved.settingsIcon === "string" && saved.settingsIcon.trim() ? saved.settingsIcon.trim().slice(0, 16) : root.defaultSettingsIcon;
                root.settingsIconSource = typeof saved.settingsIconSource === "string" && saved.settingsIconSource.startsWith("file:///") ? saved.settingsIconSource : "";
            } catch (error) {
                root.errorMessage = "Could not read saved theme. Choose a theme to reset it.";
            }
            root.ready = true;
        }
        onLoadFailed: error => {
            if (root.retryAfterReload())
                return;
            if (error !== FileViewError.FileNotFound)
                root.errorMessage = "Could not read saved theme settings.";
            root.ready = true;
        }
        onSaved: {
            root.writing = false;
            root.saved = true;
            if (root.saveQueued) {
                root.saveQueued = false;
                Qt.callLater(root.save);
            }
        }
        onSaveFailed: error => {
            root.writing = false;
            root.saveQueued = false;
            root.errorMessage = "Theme applied, but could not save it.";
            console.warn(root.errorMessage, FileViewError.toString(error));
        }
    }

    readonly property color bg: palette.bg
    readonly property color surface: palette.surface
    readonly property color overlay: palette.overlay
    readonly property color muted: palette.muted
    readonly property color subtle: palette.subtle
    readonly property color text: palette.text
    readonly property color love: palette.love
    readonly property color gold: palette.gold
    readonly property color rose: palette.rose
    readonly property color pine: palette.pine
    readonly property color foam: palette.foam
    readonly property color iris: palette.iris
    readonly property color highlightLow: palette.highlightLow
    readonly property color highlightMed: palette.highlightMed
    readonly property color highlightHigh: palette.highlightHigh

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
}
