.pragma library

function defaults() {
    return {
        lines: "animated", background: "off", duration: 300, exitDuration: 300,
        easing: "linear", lineAnimation: "fade", linePlacement: "both",
        lineThickness: 2, lineLength: 100, lineInset: 0, roundedLines: false,
        strength: 12, activeStrength: 12, activeStyle: "lines",
        backgroundShape: "kit", cornerRadius: 8, hoverColor: "accent", activeColor: "danger"
    };
}

function normalize(value) {
    const result = defaults();
    if (!value || typeof value !== "object" || Array.isArray(value)) {
        return result;
    }
    const choices = {
        lines: ["off", "instant", "animated"], background: ["off", "instant", "animated"],
        easing: ["linear", "outCubic", "inOutCubic", "outBounce"],
        lineAnimation: ["fade", "grow", "slide"], linePlacement: ["both", "outer", "inner"],
        activeStyle: ["off", "lines", "background", "both"],
        backgroundShape: ["kit", "square", "rounded", "pill"]
    };
    for (const key of Object.keys(choices)) {
        if (choices[key].includes(value[key])) {
            result[key] = value[key];
        }
    }
    const ranges = {
        duration: [60, 1000, 20], exitDuration: [60, 1000, 20],
        lineThickness: [1, 6, 1], lineLength: [20, 100, 1], lineInset: [0, 12, 1],
        strength: [0, 60, 1], activeStrength: [0, 60, 1], cornerRadius: [0, 24, 1]
    };
    for (const key of Object.keys(ranges)) {
        const [minimum, maximum, step] = ranges[key];
        if (typeof value[key] === "number" && Number.isFinite(value[key]) && value[key] >= minimum && value[key] <= maximum) {
            result[key] = Math.round(value[key] / step) * step;
        }
    }
    // Older saved styles used one duration for both directions.
    if (value.exitDuration === undefined) {
        result.exitDuration = result.duration;
    }
    if (typeof value.roundedLines === "boolean") {
        result.roundedLines = value.roundedLines;
    }
    for (const key of ["hoverColor", "activeColor"]) {
        if (["accent", "text", "success", "warning", "danger"].includes(value[key])) {
            result[key] = value[key];
        } else if (typeof value[key] === "string" && /^#[0-9a-fA-F]{6}$/.test(value[key])) {
            result[key] = value[key].toLowerCase();
        }
    }
    return result;
}

var presets = [
    {id: "classic", label: "Classic", values: {}},
    {id: "soft", label: "Soft highlight", values: {lines: "off", background: "animated", easing: "outCubic", duration: 200, exitDuration: 240, activeStyle: "background", activeColor: "accent", backgroundShape: "pill"}},
    {id: "underline", label: "Underline", values: {lineAnimation: "grow", linePlacement: "inner", lineLength: 70, roundedLines: true, easing: "outCubic", duration: 240, exitDuration: 180, activeColor: "accent"}},
    {id: "bold", label: "Bold", values: {background: "animated", lineAnimation: "slide", lineThickness: 4, lineLength: 90, roundedLines: true, strength: 24, activeStrength: 20, activeStyle: "both", easing: "outCubic", duration: 180, exitDuration: 140}}
];

function preset(id) {
    const entry = presets.find(item => item.id === id);
    return entry ? normalize(Object.assign(defaults(), entry.values)) : null;
}

function presetIndex(style) {
    const serialized = JSON.stringify(normalize(style));
    return presets.findIndex(entry => JSON.stringify(preset(entry.id)) === serialized);
}
