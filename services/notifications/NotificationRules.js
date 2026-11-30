.pragma library

function defaults() {
    return {
        allowUrgent: false,
        mutedApps: [],
        quietHours: {enabled: false, start: 22 * 60, end: 8 * 60, days: [0, 1, 2, 3, 4, 5, 6]}
    };
}

function normalize(value) {
    const result = defaults();
    if (!value || typeof value !== "object") {
        return result;
    }
    result.allowUrgent = value.allowUrgent === true;
    if (Array.isArray(value.mutedApps)) {
        const seen = new Set();
        result.mutedApps = value.mutedApps.filter(app => {
            if (!app || typeof app.key !== "string" || !/^(desktop|name):.+/.test(app.key) || typeof app.name !== "string" || seen.has(app.key)) {
                return false;
            }
            seen.add(app.key);
            return true;
        }).map(app => ({key: app.key, name: app.name}));
    }
    const hours = value.quietHours;
    if (hours && typeof hours === "object") {
        result.quietHours.enabled = hours.enabled === true;
        for (const key of ["start", "end"]) {
            if (Number.isInteger(hours[key]) && hours[key] >= 0 && hours[key] < 1440) {
                result.quietHours[key] = hours[key];
            }
        }
        if (Array.isArray(hours.days)) {
            result.quietHours.days = [...new Set(hours.days.filter(day => Number.isInteger(day) && day >= 0 && day <= 6))].sort();
        }
    }
    return result;
}

function appKey(entry) {
    const desktop = (entry.desktopEntry || "").trim().replace(/\.desktop$/i, "").toLowerCase();
    return desktop ? "desktop:" + desktop : "name:" + (entry.appName || "Application").trim().toLowerCase();
}

function groups(entries, query) {
    const terms = (query || "").trim().toLowerCase().split(/\s+/).filter(Boolean);
    const result = [];
    const byKey = new Map();
    for (const entry of entries.slice().sort((a, b) => b.timestamp - a.timestamp)) {
        const text = [entry.appName, entry.summary, entry.body].join(" ").toLowerCase();
        if (!terms.every(term => text.includes(term))) {
            continue;
        }
        const key = appKey(entry);
        let group = byKey.get(key);
        if (!group) {
            group = {key: key, name: entry.appName, entries: []};
            byKey.set(key, group);
            result.push(group);
        }
        group.entries.push(entry);
    }
    return result;
}

function applications(entries, rules) {
    const apps = new Map(rules.mutedApps.map(app => [app.key, app]));
    for (const group of groups(entries, "")) {
        apps.set(group.key, {key: group.key, name: group.name});
    }
    return [...apps.values()].sort((a, b) => a.name.localeCompare(b.name));
}

function isQuietAt(hours, date) {
    if (!hours.enabled || !hours.days.length) {
        return false;
    }
    const minute = date.getHours() * 60 + date.getMinutes();
    const today = date.getDay();
    // An overnight interval belongs to the day on which it starts.
    if (hours.start >= hours.end) {
        return (minute >= hours.start && hours.days.includes(today))
            || (minute < hours.end && hours.days.includes((today + 6) % 7));
    }
    return hours.days.includes(today) && minute >= hours.start && minute < hours.end;
}

function allowsPopup(entry, rules, silenced) {
    return !rules.mutedApps.some(app => app.key === appKey(entry))
        && (!silenced || (rules.allowUrgent && entry.urgency === 2));
}

function timeText(minutes) {
    return String(Math.floor(minutes / 60)).padStart(2, "0") + ":" + String(minutes % 60).padStart(2, "0");
}

function parseTime(text) {
    if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(text)) {
        return -1;
    }
    return Number(text.slice(0, 2)) * 60 + Number(text.slice(3));
}
