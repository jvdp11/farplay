import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

// A flat, themed button that says which key or controller button triggers it.
Button {
    id: control
    property alias glyph: hint.glyph
    property alias padIcon: hint.padIcon
    property alias key: hint.key
    property bool primary: false
    property bool outlined: true
    readonly property color textColor: primary ? theme.accentForeground : theme.foreground

    flat: true
    font.pixelSize: 14
    focusPolicy: Qt.NoFocus
    topPadding: 0
    bottomPadding: 0
    leftPadding: 14
    rightPadding: 14
    topInset: 0
    bottomInset: 0
    implicitHeight: 38
    opacity: enabled ? 1.0 : 0.4

    background: Rectangle {
        radius: theme.radius
        color: control.primary ? (control.down ? Qt.darker(theme.accent, 1.15) : control.hovered ? Qt.lighter(theme.accent, 1.08) : theme.accent)
                               : (control.down ? theme.border : control.hovered ? theme.surface : "transparent")
        border.width: control.outlined && !control.primary ? 1 : 0
        border.color: theme.border
    }

    contentItem: RowLayout {
        spacing: 10

        KeyHint {
            id: hint
            color: control.primary ? theme.accentForeground : theme.muted
        }

        Label {
            Layout.fillWidth: true
            text: control.text
            font: control.font
            color: control.textColor
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }
}
