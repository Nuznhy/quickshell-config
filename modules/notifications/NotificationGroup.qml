pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components.ui as UI
import qs.config
import qs.services.notifications

Item {
    id: root
    required property var group
    property bool expanded: false
    property bool searching: false
    readonly property bool collapsed: group.entries.length > 1 && !expanded && !searching
    // Cards fan out of the stack at 1 and tuck back under it at 0.
    property real reveal: 1
    property real stackSpread: collapsed ? 1 : 0
    property bool clearing: false
    readonly property int staggerDelay: 40
    implicitHeight: content.implicitHeight
    // Cards move with transforms so the layout changes once; the drawer
    // animates its own resize.
    clip: true
    signal expansionRequested(bool value)

    function cardReveal(index, count) {
        const spread = 0.35;
        const start = count > 1 ? spread * index / (count - 1) : 0;
        const progress = Math.max(0, Math.min(1, (reveal - start) / (1 - spread)));
        return 1 - Math.pow(1 - progress, 3);
    }
    function collapse() {
        if (Design.reducedMotion) {
            expansionRequested(false);
            return;
        }
        revealAnimation.from = reveal;
        revealAnimation.to = 0;
        revealAnimation.restart();
    }
    // Swipes every card away and returns when the last one is gone, in ms.
    function swipeAway(delay) {
        const cards = [topCard];
        for (let index = 0; index < extraCards.count; index++) {
            cards.push(extraCards.itemAt(index));
        }
        clearing = true;
        cards.forEach((card, index) => card.swipeAway(delay + Math.min(index, 5) * staggerDelay));
        return delay + Math.min(cards.length - 1, 5) * staggerDelay + topCard.swipeDuration;
    }
    function clear() {
        if (Design.reducedMotion) {
            Notifications.removeGroup(group.key);
            return;
        }
        clearTimer.interval = swipeAway(0);
        clearTimer.restart();
    }
    onCollapsedChanged: {
        if (collapsed) {
            return;
        }
        if (Design.reducedMotion) {
            reveal = 1;
            return;
        }
        revealAnimation.from = 0;
        revealAnimation.to = 1;
        revealAnimation.restart();
    }
    Behavior on stackSpread {
        NumberAnimation {
            duration: Design.motionDuration(200)
            easing.type: Easing.OutCubic
        }
    }
    NumberAnimation {
        id: revealAnimation
        target: root
        property: "reveal"
        duration: Design.motionDuration(280)
        onFinished: {
            if (to === 0) {
                root.expansionRequested(false);
            }
        }
    }
    Timer {
        id: clearTimer
        onTriggered: Notifications.removeGroup(root.group.key)
    }

    UI.ColumnLayout {
        id: content
        width: parent.width
        spacing: Design.space8
        UI.RowLayout {
            Layout.fillWidth: true
            opacity: root.clearing ? 0 : 1
            Behavior on opacity {
                NumberAnimation {
                    duration: Design.motionDuration(160)
                }
            }
            UI.Text {
                Layout.fillWidth: true
                text: root.group.name + " · " + root.group.entries.length
                textFormat: Text.PlainText
                font.bold: true
                role: "label"
                elide: Text.ElideRight
            }
            UI.Button {
                objectName: "notification-group-collapse"
                visible: !root.collapsed && root.group.entries.length > 1 && !root.searching
                text: "Show less"
                onClicked: root.collapse()
            }
            UI.Button {
                objectName: "notification-group-mute"
                text: Notifications.isAppMuted(root.group.key) ? "Unmute" : "Mute"
                Accessible.name: text + " " + root.group.name
                onClicked: Notifications.setAppMuted(root.group.key, root.group.name, !Notifications.isAppMuted(root.group.key))
            }
            UI.IconButton {
                objectName: "notification-group-clear"
                text: "×"
                Accessible.name: "Clear all notifications from " + root.group.name
                onClicked: root.clear()
            }
        }
        Item {
            id: stack
            Layout.fillWidth: true
            z: 1
            implicitHeight: topCard.implicitHeight + (root.collapsed ? root.group.entries.length > 2 ? Design.space12 : Design.space8 : 0)
            UI.Card {
                visible: root.collapsed && root.group.entries.length > 2
                x: Design.space12
                y: Design.space12 * root.stackSpread
                width: parent.width - Design.space24
                height: topCard.height
                opacity: topCard.opacity
                transform: Translate {
                    x: topCard.swipeX
                }
            }
            UI.Card {
                visible: root.collapsed
                x: Design.space8
                y: Design.space8 * root.stackSpread
                width: parent.width - Design.space16
                height: topCard.height
                opacity: topCard.opacity
                transform: Translate {
                    x: topCard.swipeX
                }
            }
            NotificationCard {
                id: topCard
                objectName: "notification-group-top"
                width: parent.width
                entry: root.group.entries[0]
                stacked: root.collapsed
                compact: root.collapsed
                groupCount: root.group.entries.length
                onExpandRequested: root.expansionRequested(true)
                onDismissed: Notifications.remove(entry.key)
            }
        }
        Repeater {
            id: extraCards
            model: root.collapsed ? [] : root.group.entries.slice(1)
            NotificationCard {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                entry: modelData
                reveal: root.cardReveal(index, extraCards.count)
                revealOffset: stack.y - y
                onDismissed: Notifications.remove(entry.key)
            }
        }
    }
}
