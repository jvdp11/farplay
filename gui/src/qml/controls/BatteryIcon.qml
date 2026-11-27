import QtQuick

// A battery: an outline with a nub, filled as far as it is charged, and a
// bolt across it while it is on external power.
Item {
    id: battery
    // 0-100, or below zero when the level isn't known.
    property int percent: -1
    property bool charging: false
    property color color: theme.foreground

    implicitWidth: Math.round(30 * root.ui)
    implicitHeight: Math.round(15 * root.ui)

    Rectangle {
        id: shell
        anchors {
            fill: parent
            rightMargin: Math.round(3 * root.ui)
        }
        radius: Math.round(4 * root.ui)
        color: "transparent"
        border.width: Math.max(1, Math.round(1.5 * root.ui))
        border.color: Qt.alpha(battery.color, 0.75)

        Rectangle {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
                margins: Math.round(3 * root.ui)
            }
            visible: battery.percent >= 0
            width: Math.max(2, (parent.width - 2 * anchors.margins) * Math.max(0, Math.min(100, battery.percent)) / 100)
            radius: Math.round(1.5 * root.ui)
            color: battery.percent >= 0 && battery.percent <= 20 && !battery.charging ? theme.colors.red : battery.color
            opacity: battery.charging ? 0.45 : 1.0
        }
    }

    Rectangle {
        anchors {
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        width: Math.round(2.5 * root.ui)
        height: parent.height * 0.42
        radius: width / 2
        color: Qt.alpha(battery.color, 0.75)
    }

    Canvas {
        id: bolt
        anchors.centerIn: shell
        width: shell.height * 0.9
        height: shell.height * 1.25
        visible: battery.charging
        property color ink: battery.color
        onInkChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, h = height;
            ctx.beginPath();
            ctx.moveTo(w * 0.62, 0);
            ctx.lineTo(w * 0.12, h * 0.56);
            ctx.lineTo(w * 0.46, h * 0.56);
            ctx.lineTo(w * 0.36, h);
            ctx.lineTo(w * 0.90, h * 0.42);
            ctx.lineTo(w * 0.55, h * 0.42);
            ctx.closePath();
            // An edge in the background's colour keeps it readable over the fill.
            ctx.lineJoin = "round";
            ctx.lineWidth = Math.max(1.5, w * 0.16);
            ctx.strokeStyle = theme.background;
            ctx.stroke();
            ctx.fillStyle = ink;
            ctx.fill();
        }
    }
}
