import QtQuick
import QtQuick.Templates as T

// A value in the stream menu: a pill with a short track in it. Up and down
// change the value, so left and right stay free for moving along the menu.
T.Control {
    id: control
    property string text: ""
    property string valueText: ""
    property real from: 0
    property real to: 1
    property real value: 0
    // How far one press of up or down moves it.
    property real keyStep: (to - from) / 20
    readonly property real position: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
    readonly property bool lit: activeFocus
    signal moved(real value)

    function nudge(steps) {
        const next = Math.max(from, Math.min(to, value + steps * keyStep));
        if (next !== value)
            moved(next);
    }

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.round(44 * root.ui)
    leftPadding: Math.round(18 * root.ui)
    rightPadding: Math.round(18 * root.ui)
    font.pixelSize: Math.round(15 * root.ui)
    focusPolicy: Qt.StrongFocus
    opacity: enabled ? 1.0 : 0.45
    scale: lit ? 1.04 : 1.0
    Keys.onUpPressed: nudge(1)
    Keys.onDownPressed: nudge(-1)

    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    background: Rectangle {
        radius: height / 2
        color: control.lit ? theme.foreground : Qt.alpha(theme.foreground, control.hovered ? 0.16 : 0.08)
        border.width: control.lit ? 0 : 1
        border.color: Qt.alpha(theme.foreground, 0.16)

        Behavior on color { ColorAnimation { duration: 140 } }
    }

    contentItem: Row {
        spacing: Math.round(12 * root.ui)

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: control.text
            font: control.font
            color: control.lit ? theme.background : theme.foreground
        }

        Item {
            id: track
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(110 * root.ui)
            height: Math.round(20 * root.ui)

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: Math.round(5 * root.ui)
                radius: height / 2
                color: Qt.alpha(control.lit ? theme.background : theme.foreground, 0.22)

                Rectangle {
                    width: Math.max(height, control.position * parent.width)
                    height: parent.height
                    radius: height / 2
                    color: theme.accent
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: control.position * (parent.width - width)
                width: Math.round(14 * root.ui)
                height: width
                radius: width / 2
                color: control.lit ? theme.background : theme.foreground
            }

            MouseArea {
                anchors {
                    fill: parent
                    margins: -Math.round(8 * root.ui)
                }
                function set(mouse) {
                    const p = Math.max(0, Math.min(1, (mouse.x + anchors.margins) / track.width));
                    control.moved(control.from + p * (control.to - control.from));
                }
                onPressed: mouse => { control.forceActiveFocus(Qt.MouseFocusReason); set(mouse); }
                onPositionChanged: mouse => set(mouse)
                onWheel: wheel => control.nudge(wheel.angleDelta.y > 0 ? 1 : -1)
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            // Wide enough for the longest value, so the pill doesn't breathe.
            width: Math.max(implicitWidth, Math.round(46 * root.ui))
            text: control.valueText
            font: control.font
            color: control.lit ? theme.background : theme.muted
        }
    }
}
