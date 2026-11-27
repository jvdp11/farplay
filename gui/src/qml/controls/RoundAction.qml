import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

// A round button with a drawn symbol and its name underneath, for the menu
// that comes up over the home screen.
AbstractButton {
    id: action
    // gear, power, moon, plus or refresh
    property string symbol: "gear"
    property bool focused: false
    // The menu brings its buttons up one after the other.
    property bool shown: true
    property int order: 0
    readonly property bool lit: focused || hovered
    readonly property real size: Math.round(92 * root.ui)

    focusPolicy: Qt.NoFocus
    opacity: shown ? 1.0 : 0.0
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
        spacing: Math.round(26 * root.ui)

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
                width: parent.width + Math.round(16 * root.ui)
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

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: action.text
            color: action.lit ? "white" : Qt.alpha("white", 0.6)
            font.pixelSize: Math.round(16 * root.ui)
            font.bold: action.focused
        }
    }
}
