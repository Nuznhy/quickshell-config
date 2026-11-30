import QtQuick
import qs.config
import qs.config as ConfigScripts

Item {
    id: root
    required property bool hovered
    property bool active: false
    property bool focused: false
    property var styleSettings: Theme.widgetStyle || ConfigScripts.WidgetStyle.defaults()
    property bool vertical: Theme.verticalBar
    property string barPosition: Theme.barPosition || (vertical ? "left" : "top")
    readonly property var options: ConfigScripts.WidgetStyle.normalize(styleSettings)
    readonly property real sideInset: vertical ? Math.max(0, (width - Theme.sideBarWidth + 8) / 2) : 0
    readonly property bool activeLines: active && ["lines", "both"].includes(options.activeStyle)
    readonly property bool activeBackground: active && ["background", "both"].includes(options.activeStyle)
    readonly property real targetLines: options.lines !== "off" && (hovered || activeLines || focused) ? 1 : 0
    readonly property real targetBackground: options.background === "off" ? 0 : hovered ? options.strength / 100 : activeBackground ? options.activeStrength / 100 : 0
    readonly property color hoverColor: resolveColor(options.hoverColor)
    readonly property color activeColor: resolveColor(options.activeColor)
    readonly property color lineColor: activeLines && !hovered && !focused ? activeColor : hoverColor
    readonly property color backgroundColor: activeBackground && !hovered ? activeColor : hoverColor
    readonly property real backgroundRadius: Math.min(width / 2, height / 2, options.backgroundShape === "pill" ? Math.min(width, height) / 2 : options.backgroundShape === "square" ? 0 : options.backgroundShape === "rounded" ? options.cornerRadius : Design.radiusControl)
    readonly property int easingType: options.easing === "outCubic" ? Easing.OutCubic : options.easing === "inOutCubic" ? Easing.InOutCubic : options.easing === "outBounce" ? Easing.OutBounce : Easing.Linear
    property real lineOpacity: 0
    property real backgroundOpacity: 0
    opacity: enabled ? 1 : Design.disabledOpacity

    function resolveColor(value) {
        return value.startsWith("#") ? value : Design.barColor(value);
    }
    function updateLines(animate) {
        lineAnimation.stop();
        if (animate && !Design.reducedMotion && options.lines === "animated") {
            lineAnimation.duration = targetLines > lineOpacity ? options.duration : options.exitDuration;
            lineAnimation.to = targetLines;
            lineAnimation.start();
        } else
            lineOpacity = targetLines;
    }
    function updateBackground(animate) {
        backgroundAnimation.stop();
        if (animate && !Design.reducedMotion && options.background === "animated") {
            backgroundAnimation.duration = targetBackground > backgroundOpacity ? options.duration : options.exitDuration;
            backgroundAnimation.to = targetBackground;
            backgroundAnimation.start();
        } else
            backgroundOpacity = targetBackground;
    }
    onTargetLinesChanged: updateLines(true)
    onTargetBackgroundChanged: updateBackground(true)
    // Mode changes also settle animations already in flight.
    onOptionsChanged: {
        updateLines(false);
        updateBackground(false);
    }
    Connections {
        target: Design
        function onReducedMotionChanged() {
            root.updateLines(false);
            root.updateBackground(false);
        }
    }
    Component.onCompleted: {
        updateLines(false);
        updateBackground(false);
    }

    NumberAnimation {
        id: lineAnimation
        target: root
        property: "lineOpacity"
        easing.type: root.easingType
    }
    NumberAnimation {
        id: backgroundAnimation
        target: root
        property: "backgroundOpacity"
        easing.type: root.easingType
    }

    Loader {
        anchors.fill: parent
        readonly property var surface: root
        sourceComponent: UiKit.visual("widgetIndicator")
    }
}
