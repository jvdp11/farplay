import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

// A round button with a drawn symbol and its name underneath, for the menus
// that come up over the home screen and over a stream.
AbstractButton {
    id: action
    // gear, power, moon, plus, refresh, speaker, mic, micoff, fit, sparkle,
    // display, window or expand
    property string symbol: "gear"
    // A quiet second line under the name, for what the button is set to.
    property string detail: ""
    // Keeps the second line's room when it is empty, so a row of these lines up.
    property bool reserveDetail: false
    property bool focused: false
    // The menu brings its buttons up one after the other.
    property bool shown: true
    property int order: 0
    readonly property bool lit: focused || hovered
    property real size: Math.round(92 * root.ui)
    property real labelSize: Math.round(16 * root.ui)

    focusPolicy: Qt.NoFocus
    opacity: !shown ? 0.0 : enabled ? 1.0 : 0.4
    transform: Translate {
        y: action.shown ? 0 : Math.round(36 * root.ui)
        Behavior on y {
            SequentialAnimation {
                PauseAnimation { duration: action.shown ? action.order * 55 : 0 }
                NumberAnimation { duration: 320; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
            }
        }
    }
    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation { duration: action.shown ? action.order * 55 : 0 }
            NumberAnimation { duration: 200 }
        }
    }
    implicitWidth: Math.round(size * 1.7)
    implicitHeight: column.implicitHeight

    contentItem: ColumnLayout {
        id: column
        // Room for the focused button to grow and wear its ring
        spacing: Math.round(action.size * 0.28)

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: action.size
            implicitHeight: action.size
            radius: width / 2
            color: action.lit ? "white" : Qt.alpha("white", 0.10)
            border.width: action.lit ? 0 : 1
            border.color: Qt.alpha("white", 0.22)
            scale: action.down ? 0.94 : action.focused ? 1.12 : 1.0

            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

            // A crisp ring in the theme's colour around the one in focus, breathing slowly.
            Rectangle {
                id: ring
                anchors.centerIn: parent
                width: parent.width + Math.round(action.size * 0.17)
                height: width
                radius: width / 2
                z: -1
                color: "transparent"
                border.width: Math.max(2, Math.round(3 * root.ui))
                border.color: theme.accent
                visible: action.focused

                SequentialAnimation on opacity {
                    running: ring.visible
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 0.45; duration: 1100; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.45; to: 1.0; duration: 1100; easing.type: Easing.InOutSine }
                }
            }

            Canvas {
                id: glyph
                anchors.centerIn: parent
                width: parent.width * 0.44
                height: width
                property color ink: action.lit ? "#14141c" : "white"
                property string what: action.symbol
                onInkChanged: requestPaint()
                onWhatChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const w = width, c = w / 2;
                    ctx.strokeStyle = ink;
                    ctx.fillStyle = ink;
                    ctx.lineWidth = Math.max(2, w * 0.1);
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    if (what === "power") {
                        ctx.beginPath();
                        ctx.arc(c, c * 1.08, w * 0.36, -Math.PI * 0.28, Math.PI * 1.28);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(c, w * 0.08);
                        ctx.lineTo(c, c);
                        ctx.stroke();
                    } else if (what === "moon") {
                        // A crescent: a disc with a bite taken out of it.
                        ctx.beginPath();
                        ctx.arc(c, c, w * 0.40, Math.PI * 0.25, Math.PI * 1.55);
                        ctx.arc(c + w * 0.22, c - w * 0.16, w * 0.34, Math.PI * 1.30, Math.PI * 0.50, true);
                        ctx.closePath();
                        ctx.fill();
                    } else if (what === "plus") {
                        ctx.beginPath();
                        ctx.moveTo(c, w * 0.14); ctx.lineTo(c, w * 0.86);
                        ctx.moveTo(w * 0.14, c); ctx.lineTo(w * 0.86, c);
                        ctx.stroke();
                    } else if (what === "refresh") {
                        ctx.beginPath();
                        ctx.arc(c, c, w * 0.34, -Math.PI * 0.15, Math.PI * 1.35);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(w * 0.62, w * 0.04);
                        ctx.lineTo(w * 0.86, w * 0.26);
                        ctx.lineTo(w * 0.56, w * 0.34);
                        ctx.closePath();
                        ctx.fill();
                    } else if (what === "speaker") {
                        ctx.beginPath();
                        ctx.moveTo(w * 0.06, w * 0.38); ctx.lineTo(w * 0.24, w * 0.38);
                        ctx.lineTo(w * 0.48, w * 0.16); ctx.lineTo(w * 0.48, w * 0.84);
                        ctx.lineTo(w * 0.24, w * 0.62); ctx.lineTo(w * 0.06, w * 0.62);
                        ctx.closePath();
                        ctx.fill();
                        ctx.stroke();
                        // Two waves leaving it.
                        ctx.beginPath();
                        ctx.arc(w * 0.50, c, w * 0.20, -Math.PI * 0.26, Math.PI * 0.26);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.arc(w * 0.50, c, w * 0.40, -Math.PI * 0.26, Math.PI * 0.26);
                        ctx.stroke();
                    } else if (what === "mic" || what === "micoff") {
                        ctx.beginPath();
                        ctx.roundedRect(w * 0.36, w * 0.04, w * 0.28, w * 0.52, w * 0.14, w * 0.14);
                        ctx.fill();
                        ctx.beginPath();
                        ctx.arc(c, w * 0.42, w * 0.30, 0, Math.PI);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(c, w * 0.72); ctx.lineTo(c, w * 0.92);
                        ctx.moveTo(w * 0.32, w * 0.92); ctx.lineTo(w * 0.68, w * 0.92);
                        ctx.stroke();
                        if (what === "micoff") {
                            // Struck through, with a gap around the stroke so it reads over the capsule.
                            ctx.globalCompositeOperation = "destination-out";
                            ctx.lineWidth = Math.max(4, w * 0.26);
                            ctx.beginPath();
                            ctx.moveTo(w * 0.14, w * 0.12); ctx.lineTo(w * 0.86, w * 0.88);
                            ctx.stroke();
                            ctx.globalCompositeOperation = "source-over";
                            ctx.lineWidth = Math.max(2, w * 0.1);
                            ctx.beginPath();
                            ctx.moveTo(w * 0.14, w * 0.12); ctx.lineTo(w * 0.86, w * 0.88);
                            ctx.stroke();
                        }
                    } else if (what === "fit") {
                        // The corners of a frame around a picture.
                        const a = w * 0.06, b = w * 0.94, t = w * 0.16, d = w * 0.84, l = w * 0.20;
                        ctx.beginPath();
                        ctx.moveTo(a, t + l); ctx.lineTo(a, t); ctx.lineTo(a + l, t);
                        ctx.moveTo(b - l, t); ctx.lineTo(b, t); ctx.lineTo(b, t + l);
                        ctx.moveTo(b, d - l); ctx.lineTo(b, d); ctx.lineTo(b - l, d);
                        ctx.moveTo(a + l, d); ctx.lineTo(a, d); ctx.lineTo(a, d - l);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.roundedRect(w * 0.30, w * 0.36, w * 0.40, w * 0.28, w * 0.04, w * 0.04);
                        ctx.fill();
                    } else if (what === "sparkle") {
                        // A large four-pointed star and a small one beside it.
                        const star = (x, y, r) => {
                            ctx.beginPath();
                            ctx.moveTo(x, y - r);
                            ctx.quadraticCurveTo(x, y, x + r, y);
                            ctx.quadraticCurveTo(x, y, x, y + r);
                            ctx.quadraticCurveTo(x, y, x - r, y);
                            ctx.quadraticCurveTo(x, y, x, y - r);
                            ctx.closePath();
                            ctx.fill();
                        };
                        ctx.lineWidth = Math.max(1, w * 0.04);
                        star(w * 0.42, w * 0.56, w * 0.42);
                        star(w * 0.80, w * 0.20, w * 0.20);
                    } else if (what === "display") {
                        ctx.beginPath();
                        ctx.roundedRect(w * 0.06, w * 0.12, w * 0.88, w * 0.56, w * 0.06, w * 0.06);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(c, w * 0.68); ctx.lineTo(c, w * 0.88);
                        ctx.moveTo(w * 0.30, w * 0.88); ctx.lineTo(w * 0.70, w * 0.88);
                        ctx.stroke();
                    } else if (what === "window") {
                        // A window with its title bar.
                        ctx.beginPath();
                        ctx.roundedRect(w * 0.08, w * 0.14, w * 0.84, w * 0.72, w * 0.08, w * 0.08);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(w * 0.08, w * 0.36); ctx.lineTo(w * 0.92, w * 0.36);
                        ctx.stroke();
                    } else if (what === "expand") {
                        // Two arrows pulling the corners apart.
                        ctx.beginPath();
                        ctx.moveTo(w * 0.58, w * 0.42); ctx.lineTo(w * 0.90, w * 0.10);
                        ctx.moveTo(w * 0.60, w * 0.10); ctx.lineTo(w * 0.90, w * 0.10); ctx.lineTo(w * 0.90, w * 0.40);
                        ctx.moveTo(w * 0.42, w * 0.58); ctx.lineTo(w * 0.10, w * 0.90);
                        ctx.moveTo(w * 0.10, w * 0.60); ctx.lineTo(w * 0.10, w * 0.90); ctx.lineTo(w * 0.40, w * 0.90);
                        ctx.stroke();
                    } else {
                        // A gear: a ring with eight teeth and a hole.
                        ctx.lineWidth = Math.max(2, w * 0.14);
                        for (let i = 0; i < 8; i++) {
                            const a = i * Math.PI / 4;
                            ctx.beginPath();
                            ctx.moveTo(c + Math.cos(a) * w * 0.30, c + Math.sin(a) * w * 0.30);
                            ctx.lineTo(c + Math.cos(a) * w * 0.44, c + Math.sin(a) * w * 0.44);
                            ctx.stroke();
                        }
                        ctx.lineWidth = Math.max(2, w * 0.12);
                        ctx.beginPath();
                        ctx.arc(c, c, w * 0.24, 0, 2 * Math.PI);
                        ctx.stroke();
                    }
                }
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: Math.round(2 * root.ui)

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: action.text
                color: action.lit ? "white" : Qt.alpha("white", 0.6)
                font.pixelSize: action.labelSize
                font.bold: action.focused
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                visible: action.detail !== "" || action.reserveDetail
                text: action.detail
                color: Qt.alpha("white", action.lit ? 0.7 : 0.45)
                font.pixelSize: Math.round(action.labelSize * 0.86)
            }
        }
    }
}
