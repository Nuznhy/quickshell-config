import QtQuick

Item {
    id: root
    required property var surface
    clip: true
    readonly property real progress: Math.max(0, Math.min(1, surface.lineOpacity))
    readonly property real span: surface.vertical ? height : width
    readonly property real crossSpan: surface.vertical ? width - surface.sideInset * 2 : height
    readonly property real thickness: Math.min(surface.options.lineThickness, Math.max(0, crossSpan / 2))
    readonly property real inset: Math.min(surface.options.lineInset, Math.max(0, crossSpan / 2 - thickness))
    readonly property real fullLength: span * surface.options.lineLength / 100
    readonly property real length: fullLength * (surface.options.lineAnimation === "grow" ? progress : 1)
    readonly property real offset: (span - length) / 2 - (surface.options.lineAnimation === "slide" ? (span + fullLength) / 2 * (1 - progress) : 0)
    readonly property bool outerLeading: surface.barPosition === "top" || surface.barPosition === "left"

    component Edge: Rectangle {
        required property bool leading
        objectName: leading ? "widget-leading-line" : "widget-trailing-line"
        visible: root.surface.options.linePlacement === "both" || (root.surface.options.linePlacement === "outer" ? leading === root.outerLeading : leading !== root.outerLeading)
        width: root.surface.vertical ? root.thickness : root.length
        height: root.surface.vertical ? root.length : root.thickness
        x: root.surface.vertical ? (leading ? root.surface.sideInset + root.inset : root.width - root.surface.sideInset - root.inset - width) : root.offset
        y: root.surface.vertical ? root.offset : (leading ? root.inset : root.height - root.inset - height)
        radius: root.surface.options.roundedLines ? root.thickness / 2 : 0
        color: root.surface.lineColor
        opacity: root.surface.options.lineAnimation === "fade" ? root.progress : root.progress > 0 ? 1 : 0
    }
    Edge {
        leading: true
    }
    Edge {
        leading: false
    }
}
