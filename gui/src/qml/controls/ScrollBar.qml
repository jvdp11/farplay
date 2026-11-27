import QtQuick
import QtQuick.Templates as T

// A thin rounded thumb that brightens while the view moves or it is grabbed.
T.ScrollBar {
    id: control
    readonly property real thick: Math.round(6 * root.ui)

    implicitWidth: vertical ? thick + leftPadding + rightPadding : 0
    implicitHeight: vertical ? 0 : thick + topPadding + bottomPadding
    padding: Math.round(4 * root.ui)
    minimumSize: 0.08
    visible: policy !== T.ScrollBar.AlwaysOff && size < 1.0

    contentItem: Rectangle {
        implicitWidth: control.thick
        implicitHeight: control.thick
        radius: control.thick / 2
        color: theme.foreground
        opacity: control.pressed ? 0.75 : control.active || control.hovered ? 0.5 : 0.22

        Behavior on opacity { NumberAnimation { duration: 200 } }
    }

    background: Rectangle {
        radius: width / 2
        color: Qt.alpha(theme.foreground, 0.06)
        visible: control.pressed || control.hovered
    }
}
