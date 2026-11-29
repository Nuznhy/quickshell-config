.pragma library

// Search destinations belong to settings navigation, not the service layer.
var entries = [
    { title: "UI kit", page: 0, section: "kit", keywords: "design controls look style" },
    { title: "Colors and light / dark mode", page: 0, section: "colors", keywords: "palette theme wallpaper material" },
    { title: "Fonts, text and settings icon", page: 0, section: "typography", keywords: "font size family glyph typography desktop system monospace terminal editor" },
    { title: "Bar layout and hidden widgets", page: 1, tab: 0, keywords: "reorder move show hide reset undo" },
    { title: "Bar position and spacing", page: 1, tab: 1, section: "geometry", keywords: "top bottom left right margin padding edge opacity transparency rounding radius" },
    { title: "Widget styling", page: 1, tab: 1, section: "widget-style", keywords: "hover highlight animation duration strength active underline" },
    { title: "Bar displays", page: 1, tab: 1, section: "displays", keywords: "monitor screen visibility enable disable" },
    { title: "Clock and calendar", page: 1, widget: "clock", keywords: "time date format timezone events feed ical" },
    { title: "Workspaces", page: 1, widget: "workspaces", keywords: "workspace icons labels numbers previews" },
    { title: "PC monitoring", page: 1, widget: "monitoring", keywords: "cpu gpu memory temperature sensors disk network" },
    { title: "Wallpapers", page: 2, keywords: "background image folder monitor wallhaven download" },
    { title: "Application themes", page: 3, keywords: "apps sync gtk qt terminal kitty firefox hyprland colors" },
    { title: "Lock screen", page: 4, keywords: "lock password suspend authentication clock background" }
];

function search(query) {
    const terms = query.toLowerCase().trim().split(/\s+/).filter(Boolean);
    if (!terms.length)
        return [];
    return entries.filter(entry => {
        const text = (entry.title + " " + entry.keywords).toLowerCase();
        return terms.every(term => text.includes(term));
    });
}
