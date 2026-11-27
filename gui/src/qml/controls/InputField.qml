import QtQuick
import QtQuick.Templates as T

// A text field in the interface's own style: a rounded plate whose edge turns
// solid with the focus and takes the accent while it is being typed in.
T.TextField {
    id: control
    // Whether keys go into the text; a field that is only passed over isn't.
    property bool editing: true

    implicitWidth: Math.round(240 * root.ui)
    implicitHeight: Math.round(50 * root.ui)
    leftPadding: Math.round(16 * root.ui)
    rightPadding: Math.round(16 * root.ui)
    verticalAlignment: TextInput.AlignVCenter
    color: theme.foreground
    selectionColor: theme.accent
    selectedTextColor: theme.accentForeground
    placeholderTextColor: theme.muted
    selectByMouse: true
    opacity: enabled ? 1.0 : 0.5
    cursorDelegate: Rectangle {
        width: Math.max(2, Math.round(2 * root.ui))
        radius: width / 2
        color: theme.accent
        visible: control.activeFocus && control.editing && !control.readOnly

        // The caret rests lit while typing and blinks when left alone.
        SequentialAnimation on opacity {
            running: control.activeFocus && control.editing && control.visible
            loops: Animation.Infinite
            PauseAnimation { duration: 500 }
            NumberAnimation { to: 0; duration: 120 }
            PauseAnimation { duration: 380 }
            NumberAnimation { to: 1; duration: 120 }
        }
    }

    background: Rectangle {
        radius: root.corner
        color: Qt.alpha(theme.surface, control.hovered || control.activeFocus ? 0.95 : 0.7)
        border.width: control.activeFocus ? Math.max(2, Math.round(2 * root.ui)) : 1
        border.color: !control.activeFocus ? theme.border : control.editing ? theme.accent : theme.foreground

        Behavior on border.color { ColorAnimation { duration: 120 } }
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    Text {
        anchors {
            fill: parent
            leftMargin: control.leftPadding
            rightMargin: control.rightPadding
        }
        visible: !control.length && !control.preeditText
        text: control.placeholderText
        font: control.font
        color: control.placeholderTextColor
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: control.horizontalAlignment
        elide: Text.ElideRight
    }
}
