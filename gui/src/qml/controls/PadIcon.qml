import QtQuick
import QtQuick.Controls

// A controller button, drawn: the face shapes, the D-pad with one arm lit,
// sticks with the way they are pushed, and labelled chips for the rest.
// `name` is the button's name as the backend gives it ("Cross", "D-Pad Left").
Item {
    id: icon
    property string name: ""
    property color color: theme.foreground

    readonly property string kind: {
        const n = name;
        if (n === "Cross" || n === "Moon" || n === "Box" || n === "Pyramid")
            return "face";
        if (n.startsWith("D-Pad"))
            return "dpad";
        if (n.indexOf("Stick") >= 0)
            return "stick";
        if (n === "Options" || n === "Share" || n === "Touchpad")
            return "glyph";
        return "label";
    }
    readonly property string direction: {
        const n = name;
        if (n.endsWith("Left")) return "left";
        if (n.endsWith("Right")) return "right";
        if (n.endsWith("Up")) return "up";
        if (n.endsWith("Down")) return "down";
        if (n.endsWith(" X")) return "x";
        if (n.endsWith(" Y")) return "y";
        return "";
    }
    readonly property string label: kind === "stick" ? (name.startsWith("Left") ? "L" : "R")
                                  : kind === "label" ? (name === "MIC" ? "Mic" : name) : ""
    readonly property bool wide: kind === "label" && label.length > 2 || name === "Touchpad"
    readonly property real unit: Math.round(34 * root.ui)

    implicitHeight: unit
    implicitWidth: wide ? Math.round(unit * 1.9) : unit

    Canvas {
        id: canvas
        anchors.fill: parent
        property color ink: icon.color
        property string what: icon.name
        onInkChanged: requestPaint()
        onWhatChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, h = height, u = icon.unit;
            const line = Math.max(1.5, u * 0.07);
            const dim = Qt.alpha(ink, 0.45);
            ctx.lineWidth = line;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.strokeStyle = dim;
            ctx.fillStyle = ink;

            function ring(cx, cy, r) {
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, 2 * Math.PI);
                ctx.stroke();
            }
            function pill() {
                const r = h / 2 - line;
                ctx.beginPath();
                ctx.moveTo(r + line, line);
                ctx.lineTo(w - r - line, line);
                ctx.arc(w - r - line, h / 2, r, -Math.PI / 2, Math.PI / 2);
                ctx.lineTo(r + line, h - line);
                ctx.arc(r + line, h / 2, r, Math.PI / 2, 3 * Math.PI / 2);
                ctx.stroke();
            }

            if (icon.kind === "face") {
                ring(w / 2, h / 2, u / 2 - line);
                ctx.strokeStyle = ink;
                ctx.lineWidth = line * 1.2;
                const c = u / 2, s = u * 0.17;
                ctx.beginPath();
                if (what === "Cross") {
                    ctx.moveTo(c - s, c - s); ctx.lineTo(c + s, c + s);
                    ctx.moveTo(c + s, c - s); ctx.lineTo(c - s, c + s);
                } else if (what === "Moon") {
                    ctx.arc(c, c, s * 1.15, 0, 2 * Math.PI);
                } else if (what === "Box") {
                    ctx.rect(c - s, c - s, 2 * s, 2 * s);
                } else {
                    ctx.moveTo(c, c - s * 1.2); ctx.lineTo(c + s * 1.25, c + s); ctx.lineTo(c - s * 1.25, c + s); ctx.closePath();
                }
                ctx.stroke();
            } else if (icon.kind === "dpad") {
                // Four arms around a centre; the pressed one is filled.
                const c = u / 2, a = u * 0.15, len = u * 0.42;
                const arms = {
                    up: [c - a, c - len, 2 * a, len - a],
                    down: [c - a, c + a, 2 * a, len - a],
                    left: [c - len, c - a, len - a, 2 * a],
                    right: [c + a, c - a, len - a, 2 * a]
                };
                for (const d in arms) {
                    const r = arms[d];
                    ctx.beginPath();
                    ctx.rect(r[0], r[1], r[2], r[3]);
                    if (d === icon.direction) {
                        ctx.fillStyle = ink;
                        ctx.fill();
                    } else {
                        ctx.strokeStyle = dim;
                        ctx.stroke();
                    }
                }
            } else if (icon.kind === "stick") {
                const cx = w / 2, cy = h / 2, r = u * 0.27;
                ring(cx, cy, r);
                // An arrowhead on the side the stick is pushed to.
                const t = u * 0.10, off = r + u * 0.09;
                function head(dx, dy) {
                    ctx.beginPath();
                    ctx.moveTo(cx + dx * (off + t), cy + dy * (off + t));
                    ctx.lineTo(cx + dx * off - dy * t, cy + dy * off - dx * t);
                    ctx.lineTo(cx + dx * off + dy * t, cy + dy * off + dx * t);
                    ctx.closePath();
                    ctx.fillStyle = ink;
                    ctx.fill();
                }
                const d = icon.direction;
                if (d === "left" || d === "x") head(-1, 0);
                if (d === "right" || d === "x") head(1, 0);
                if (d === "up" || d === "y") head(0, -1);
                if (d === "down" || d === "y") head(0, 1);
            } else if (icon.kind === "glyph") {
                if (what === "Touchpad") {
                    const r = u * 0.16;
                    ctx.beginPath();
                    ctx.moveTo(r + line, h * 0.2);
                    ctx.lineTo(w - r - line, h * 0.2);
                    ctx.arcTo(w - line, h * 0.2, w - line, h * 0.2 + r, r);
                    ctx.lineTo(w - line, h * 0.8 - r);
                    ctx.arcTo(w - line, h * 0.8, w - r - line, h * 0.8, r);
                    ctx.lineTo(r + line, h * 0.8);
                    ctx.arcTo(line, h * 0.8, line, h * 0.8 - r, r);
                    ctx.lineTo(line, h * 0.2 + r);
                    ctx.arcTo(line, h * 0.2, r + line, h * 0.2, r);
                    ctx.strokeStyle = ink;
                    ctx.stroke();
                } else {
                    ring(w / 2, h / 2, u / 2 - line);
                    ctx.strokeStyle = ink;
                    ctx.lineWidth = line * 1.1;
                    const c = u / 2, s = u * 0.17;
                    ctx.beginPath();
                    if (what === "Options") {
                        for (let i = -1; i <= 1; i++) {
                            ctx.moveTo(c - s, c + i * s * 0.8);
                            ctx.lineTo(c + s, c + i * s * 0.8);
                        }
                    } else {
                        // Share: three short rays fanning upward.
                        ctx.moveTo(c, c + s * 0.9); ctx.lineTo(c, c - s);
                        ctx.moveTo(c - s * 0.7, c + s * 0.9); ctx.lineTo(c - s * 1.2, c - s * 0.5);
                        ctx.moveTo(c + s * 0.7, c + s * 0.9); ctx.lineTo(c + s * 1.2, c - s * 0.5);
                    }
                    ctx.stroke();
                }
            } else if (icon.wide) {
                pill();
            } else {
                ring(w / 2, h / 2, u / 2 - line);
            }
        }
    }

    Label {
        anchors.centerIn: parent
        visible: icon.label !== ""
        text: icon.label
        color: icon.color
        font.pixelSize: Math.round(icon.unit * (icon.kind === "stick" ? 0.30 : 0.38))
        font.bold: true
    }
}
