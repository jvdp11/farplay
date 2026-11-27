import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

// A pill button. The one with the focus (the controller's, the pointer's, or
// the dialog's default) turns solid, the way a console marks where you are.
Button {
    id: control
    property alias glyph: hint.glyph
    property alias pad: hint.pad
    property alias key: hint.key
    // The default action of a dialog, lit without having the focus.
    property bool primary: false
    // Set by views that move a focus between buttons with the D-pad.
    property bool focused: false
    property bool outlined: true
    readonly property bool lit: focused || hovered || (primary && enabled)
    readonly property color textColor: lit ? theme.background : theme.foreground

    flat: true
    focusPolicy: Qt.NoFocus
    font.pixelSize: Math.round(16 * root.ui)
    topPadding: 0
    bottomPadding: 0
    leftPadding: Math.round(22 * root.ui)
    rightPadding: Math.round(22 * root.ui)
    topInset: 0
    bottomInset: 0
    implicitHeight: Math.round(46 * root.ui)
    opacity: enabled ? 1.0 : 0.5
    // Pressing sinks the button a little; the focus lifts it.
    scale: down ? 0.95 : focused ? 1.05 : 1.0

    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    background: Rectangle {
        radius: height / 2
        color: control.lit ? (control.down ? Qt.darker(theme.foreground, 1.2) : theme.foreground)
                           : control.outlined ? Qt.alpha(theme.foreground, 0.10) : "transparent"
        border.width: control.outlined && !control.lit ? 1 : 0
        border.color: Qt.alpha(theme.foreground, 0.22)

        Behavior on color { ColorAnimation { duration: 140 } }
    }

    contentItem: RowLayout {
        spacing: Math.round(10 * root.ui)

        KeyHint {
            id: hint
            color: control.lit ? theme.background : theme.muted
        }

        Label {
            Layout.fillWidth: true
            text: control.text
            font: control.font
            color: control.textColor
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight

            Behavior on color { ColorAnimation { duration: 140 } }
        }
    }
}
