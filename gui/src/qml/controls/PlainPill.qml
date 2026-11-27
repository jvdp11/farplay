import QtQuick
import QtQuick.Controls

// The pill look for a button that brings its own key handling.
Button {
    id: control
    property bool danger: false
    readonly property bool lit: visualFocus || hovered

    flat: true
    topInset: 0
    bottomInset: 0
    leftPadding: Math.round(22 * root.ui)
    rightPadding: Math.round(22 * root.ui)
    implicitHeight: Math.round(42 * root.ui)
    font.pixelSize: Math.round(15 * root.ui)

    background: Rectangle {
        radius: height / 2
        color: control.lit ? (control.danger ? theme.colors.red : theme.foreground) : Qt.alpha(theme.foreground, 0.10)
        border.width: control.lit ? 0 : 1
        border.color: Qt.alpha(theme.foreground, 0.22)

        Behavior on color { ColorAnimation { duration: 120 } }
    }

    contentItem: Label {
        text: control.text
        font: control.font
        color: control.lit ? theme.background : theme.foreground
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
