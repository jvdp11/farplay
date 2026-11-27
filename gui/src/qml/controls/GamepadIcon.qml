import QtQuick

// A game controller in outline: two grips, a D-pad on one side and buttons
// on the other.
Canvas {
    id: pad
    property color color: theme.foreground
    implicitWidth: Math.round(34 * root.ui)
    implicitHeight: Math.round(24 * root.ui)
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const w = width, h = height;
        const line = Math.max(1.5, w * 0.055);
        ctx.strokeStyle = color;
        ctx.fillStyle = color;
        ctx.lineWidth = line;
        ctx.lineJoin = "round";
        ctx.lineCap = "round";
        const l = line, r = w - line, t = h * 0.12, b = h - line;
        ctx.beginPath();
        ctx.moveTo(w * 0.30, t);
        ctx.lineTo(w * 0.70, t);
        ctx.bezierCurveTo(w * 0.86, t, r - w * 0.02, h * 0.30, r, h * 0.62);
        ctx.bezierCurveTo(r + w * 0.01, h * 0.92, w * 0.80, b + h * 0.02, w * 0.72, h * 0.72);
        ctx.bezierCurveTo(w * 0.68, h * 0.60, w * 0.60, h * 0.60, w * 0.50, h * 0.60);
        ctx.bezierCurveTo(w * 0.40, h * 0.60, w * 0.32, h * 0.60, w * 0.28, h * 0.72);
        ctx.bezierCurveTo(w * 0.20, b + h * 0.02, l - w * 0.01, h * 0.92, l, h * 0.62);
        ctx.bezierCurveTo(l + w * 0.02, h * 0.30, w * 0.14, t, w * 0.30, t);
        ctx.closePath();
        ctx.stroke();
        // D-pad
        const dx = w * 0.30, dy = h * 0.38, d = w * 0.055;
        ctx.beginPath();
        ctx.moveTo(dx - d, dy); ctx.lineTo(dx + d, dy);
        ctx.moveTo(dx, dy - d); ctx.lineTo(dx, dy + d);
        ctx.stroke();
        // Buttons
        ctx.beginPath();
        ctx.arc(w * 0.66, h * 0.38, w * 0.028, 0, 2 * Math.PI);
        ctx.fill();
        ctx.beginPath();
        ctx.arc(w * 0.74, h * 0.30, w * 0.028, 0, 2 * Math.PI);
        ctx.fill();
    }
}
