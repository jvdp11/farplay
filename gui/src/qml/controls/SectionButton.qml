import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

// One entry in the settings' list of sections. The entry in focus is solid;
// the current section stays marked while the focus is in its settings.
ItemDelegate {
    id: control
    property bool selected: false
    // Whether the list itself has the focus.
    property bool listFocused: false
    readonly property bool lit: selected && listFocused
    padding: 0
    height: Math.round(58 * root.ui)
    focusPolicy: Qt.NoFocus
    font.pixelSize: Math.round(18 * root.ui)

    background: Rectangle {
        radius: height / 2
        color: control.lit ? theme.foreground
             : control.selected ? Qt.alpha(theme.foreground, 0.14)
             : control.hovered ? Qt.alpha(theme.foreground, 0.07) : "transparent"

        Behavior on color { ColorAnimation { duration: 140 } }
    }

    contentItem: Label {
        leftPadding: Math.round(26 * root.ui)
        text: control.text
        font: control.font
        color: control.lit ? theme.background : control.selected ? theme.foreground : theme.muted
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }
}
