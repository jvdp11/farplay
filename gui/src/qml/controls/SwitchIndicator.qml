import QtQuick

// The sliding switch, for a check box that brings its own key handling.
Rectangle {
    id: track
    required property Item control

    implicitWidth: Math.round(46 * root.ui)
    implicitHeight: Math.round(26 * root.ui)
    x: control.leftPadding
    y: control.topPadding + (control.availableHeight - height) / 2
    radius: height / 2
    color: control.checked ? theme.accent : Qt.alpha(theme.foreground, 0.16)
    border.width: control.visualFocus ? Math.max(2, Math.round(2 * root.ui)) : 0
    border.color: theme.foreground

    Behavior on color { ColorAnimation { duration: 140 } }

    Rectangle {
        readonly property real gap: Math.round(4 * root.ui)
        width: parent.height - 2 * gap
        height: width
        y: gap
        x: track.control.checked ? parent.width - width - gap : gap
        radius: width / 2
        color: track.control.checked ? theme.accentForeground : theme.foreground

        Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }
}
