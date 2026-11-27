import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

// One entry in a vertical list of sections: the settings' categories.
ItemDelegate {
    id: control
    // Whether this is the section being shown.
    property bool selected: false
    padding: 0
    height: Math.round(58 * root.ui)
    focusPolicy: Qt.NoFocus
    font.pixelSize: Math.round(18 * root.ui)

    background: Rectangle {
        radius: theme.radius
        color: control.selected ? Qt.alpha(theme.surface, 0.95) : control.hovered ? Qt.alpha(theme.surface, 0.5) : "transparent"

        Behavior on color { ColorAnimation { duration: 140 } }

        Rectangle {
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: Math.max(3, Math.round(4 * root.ui))
            color: theme.accent
            visible: control.selected
        }
    }

    contentItem: Label {
        leftPadding: Math.round(24 * root.ui)
        text: control.text
        font: control.font
        color: control.selected ? theme.foreground : theme.muted
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
