.pragma library

function insets(edge, barDepth, sideMargin) {
    const gap = {top: 12, right: 16, bottom: 24, left: 16};
    if (edge) {
        gap[edge] += barDepth;
        if (edge === "top") {
            gap.right += sideMargin;
        }
    }
    return gap;
}
