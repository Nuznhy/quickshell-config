.pragma library

function feeds(value) {
    if (!Array.isArray(value)) {
        return [{id: "default", name: "Calendar", enabled: true}];
    }
    const seen = new Set();
    return value.filter(feed => {
        if (!feed || typeof feed.id !== "string" || !/^[a-zA-Z0-9_-]{1,64}$/.test(feed.id) || seen.has(feed.id)) {
            return false;
        }
        seen.add(feed.id);
        return true;
    }).slice(0, 8).map(feed => ({id: feed.id, name: (typeof feed.name === "string" ? feed.name.trim().slice(0, 100) : "") || "Calendar", enabled: feed.enabled !== false}));
}

function upcoming(events, now) {
    const day = Qt.formatDate(now, "yyyy-MM-dd");
    return events.filter(event => event.allDay ? event.endDay > day : event.end > now.getTime() || event.start >= now.getTime()).sort((a, b) => {
        const aDay = a.allDay ? (a.startDay < day ? day : a.startDay) : Qt.formatDate(new Date(a.start), "yyyy-MM-dd");
        const bDay = b.allDay ? (b.startDay < day ? day : b.startDay) : Qt.formatDate(new Date(b.start), "yyyy-MM-dd");
        return aDay.localeCompare(bDay) || Number(b.allDay) - Number(a.allDay) || (a.start || 0) - (b.start || 0) || a.title.localeCompare(b.title);
    });
}

function eventsOn(events, day) {
    const key = Qt.formatDate(day, "yyyy-MM-dd");
    const first = new Date(day.getFullYear(), day.getMonth(), day.getDate()).getTime();
    const last = new Date(day.getFullYear(), day.getMonth(), day.getDate() + 1).getTime();
    return events.filter(event => event.allDay ? event.startDay <= key && key < event.endDay : event.start < last && (event.end > first || event.start === event.end && event.start >= first));
}

function nextMeeting(events, now) {
    return events.filter(event => !event.allDay && !event.free && (event.end > now.getTime() || event.start >= now.getTime()))
        .sort((a, b) => a.start - b.start)[0] || null;
}

function reminderKey(event) {
    return event.id + ":" + event.start;
}

function due(events, now, minutes, delivered) {
    const seen = new Set();
    return events.filter(event => {
        const key = reminderKey(event);
        if (!event.id || event.allDay || event.free || event.start <= now.getTime() || event.start - now.getTime() > minutes * 60000 || delivered[key] || seen.has(key)) {
            return false;
        }
        seen.add(key);
        return true;
    }).sort((a, b) => a.start - b.start);
}
