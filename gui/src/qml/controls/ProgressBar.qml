import QtQuick
import QtQuick.Templates as T

// A pill that fills with the accent. With nothing to measure, a short piece
// of it runs along the track instead.
T.ProgressBar {
    id: control
    implicitWidth: Math.round(240 * root.ui)
    implicitHeight: Math.round(8 * root.ui)

    background: Rectangle {
        radius: height / 2
        color: Qt.alpha(theme.foreground, 0.16)
    }

    contentItem: Item {
        clip: true

        Rectangle {
            visible: !control.indeterminate
            width: Math.max(height, control.visualPosition * parent.width)
            height: parent.height
            radius: height / 2
            color: theme.accent

            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }

        Rectangle {
            id: runner
            visible: control.indeterminate
            width: parent.width * 0.3
            height: parent.height
            radius: height / 2
            color: theme.accent

            NumberAnimation on x {
                running: control.indeterminate && control.visible
                loops: Animation.Infinite
                from: -runner.width
                to: control.width
                duration: 1300
                easing.type: Easing.InOutSine
            }
        }
    }
}
