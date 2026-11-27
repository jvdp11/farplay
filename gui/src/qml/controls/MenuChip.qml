import QtQuick
import QtQuick.Templates as T

// A pill in the stream menu. The one in focus is solid; one that is switched
// on carries the accent.
T.Button {
    id: control
    // Whether the thing this pill stands for is on.
    property bool on: false
    // Shows a dot for on and off; plain actions have none.
    property bool toggle: false
    readonly property bool lit: activeFocus
    signal activated()

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.round(44 * root.ui)
    leftPadding: Math.round(18 * root.ui)
    rightPadding: Math.round(18 * root.ui)
    font.pixelSize: Math.round(15 * root.ui)
    opacity: enabled ? 1.0 : 0.45
    scale: down ? 0.95 : lit ? 1.04 : 1.0
    onClicked: activated()
    Keys.onReturnPressed: activated()
    Keys.onEnterPressed: activated()

    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    background: Rectangle {
        radius: height / 2
        color: control.lit ? theme.foreground
             : control.on ? Qt.alpha(theme.accent, control.hovered ? 0.34 : 0.24)
             : Qt.alpha(theme.foreground, control.hovered ? 0.16 : 0.08)
        border.width: control.lit ? 0 : 1
        border.color: control.on ? Qt.alpha(theme.accent, 0.8) : Qt.alpha(theme.foreground, 0.16)

        Behavior on color { ColorAnimation { duration: 140 } }
    }

    contentItem: Row {
        spacing: Math.round(9 * root.ui)

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: control.toggle
            width: Math.round(9 * root.ui)
            height: width
            radius: width / 2
            color: control.on ? theme.accent : "transparent"
            border.width: control.on ? 0 : Math.max(1, Math.round(1.5 * root.ui))
            border.color: control.lit ? Qt.alpha(theme.background, 0.6) : theme.muted
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: control.text
            font: control.font
            color: control.lit ? theme.background : theme.foreground

            Behavior on color { ColorAnimation { duration: 140 } }
        }
    }
}
