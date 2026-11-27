import QtQuick
import QtQuick.Controls

// A tab as a pill. The bar is walked with L1 and R1 rather than focused, so
// the current tab is simply the solid one.
TabButton {
    id: control
    focusPolicy: Qt.NoFocus
    width: implicitWidth
    topInset: 0
    bottomInset: 0
    leftPadding: Math.round(18 * root.ui)
    rightPadding: Math.round(18 * root.ui)
    implicitHeight: Math.round(40 * root.ui)
    font.pixelSize: Math.round(15 * root.ui)

    background: Rectangle {
        radius: height / 2
        color: control.checked ? theme.foreground
             : control.hovered ? Qt.alpha(theme.foreground, 0.10) : "transparent"

        Behavior on color { ColorAnimation { duration: 140 } }
    }

    contentItem: Label {
        text: control.text
        font: control.font
        color: control.checked ? theme.background : theme.muted
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
