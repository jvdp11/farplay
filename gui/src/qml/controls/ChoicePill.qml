import QtQuick
import QtQuick.Controls

// One of a few choices in a row. The one in effect carries the accent; the
// one in focus turns solid like every other button. The owner moves the focus
// between them and decides what choosing does.
Button {
    id: control
    property bool selected: false
    // Quieter and smaller, for an action that sits beside a heading.
    property bool quiet: false
    // Shown in the dialog's help line while it has focus or the pointer.
    property string help: ""
    // The name the settings' search lists it under.
    property string searchName: ""
    readonly property bool lit: visualFocus || hovered

    onHoveredChanged: {
        if (!help)
            return;
        if (hovered)
            root.hoverHelp = help;
        else if (root.hoverHelp === help)
            root.hoverHelp = "";
    }

    flat: true
    topInset: 0
    bottomInset: 0
    leftPadding: Math.round((quiet ? 16 : 22) * root.ui)
    rightPadding: Math.round((quiet ? 16 : 22) * root.ui)
    implicitHeight: Math.round((quiet ? 34 : 44) * root.ui)
    font.pixelSize: Math.round((quiet ? 14 : 16) * root.ui)
    opacity: enabled ? 1.0 : 0.4
    scale: down ? 0.96 : 1.0

    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    background: Rectangle {
        radius: height / 2
        color: control.lit && control.enabled ? theme.foreground
             : control.selected ? theme.accent
             : Qt.alpha(theme.foreground, control.quiet ? 0.0 : 0.10)
        border.width: (control.lit && control.enabled) || control.selected ? 0 : 1
        border.color: Qt.alpha(theme.foreground, 0.22)

        Behavior on color { ColorAnimation { duration: 120 } }
    }

    contentItem: Row {
        spacing: Math.round(8 * root.ui)

        // Says "this is the one in effect" even while the focus paints it solid.
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(8 * root.ui)
            height: width
            radius: width / 2
            visible: control.selected
            color: control.lit ? theme.accent : theme.accentForeground
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: control.text
            font: control.font
            color: control.lit && control.enabled ? theme.background
                 : control.selected ? theme.accentForeground
                 : control.quiet ? theme.muted : theme.foreground
        }
    }
}
