.pragma library

function geometry(width, height, edge, depth) {
    const left = 16 + (edge === "left" ? depth : 0);
    const right = 16 + (edge === "right" ? depth : 0);
    const available = Math.max(1, width - left - right);
    return {
        width: Math.min(300, available),
        left: left + Math.max(0, (available - 300) / 2),
        bottom: Math.min(Math.max(0, height - 1), 32 + (edge === "bottom" ? depth : 0))
    };
}
