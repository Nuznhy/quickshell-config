pragma Singleton
import QtQuick

QtObject {
    property bool ready: true
    property bool enabled: true
    property bool busy: false
    property bool failed: false
    property string message: ""
    property bool showNextMeeting: false
    property bool remindersEnabled: false
    property int reminderMinutes: 10
    property var feeds: [
        {
            id: "work",
            name: "Work",
            enabled: true
        },
        {
            id: "personal",
            name: "Personal",
            enabled: true
        }
    ]
    readonly property var activeFeeds: enabled ? feeds.filter(feed => feed.enabled) : []
    function persist() {
    }
    function setFeedEnabled(id, value) {
        feeds = feeds.map(feed => feed.id === id ? Object.assign({}, feed, {
                enabled: value
            }) : feed);
    }
    function forget(id) {
        feeds = feeds.filter(feed => feed.id !== id);
    }
    function save(url, name, id) {
        const next = {
            id: id || "new",
            name: name,
            enabled: true
        };
        feeds = id ? feeds.map(feed => feed.id === id ? next : feed) : feeds.concat([next]);
        return true;
    }
}
