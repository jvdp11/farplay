import QtQuick
import QtQuick.Templates as T

// A track that fills with the accent up to a round knob. The knob grows and
// takes a ring while the slider has the focus.
T.Slider {
    id: control
    // What this control does, shown in the dialog's help line while it has
    // focus or the pointer is over it.
    property string help: ""
    onHoveredChanged: {
        if (!help)
            return;
        if (hovered)
            root.hoverHelp = help;
        else if (root.hoverHelp === help)
            root.hoverHelp = "";
    }
    Component.onDestruction: {
        if (help && root.hoverHelp === help)
            root.hoverHelp = "";
    }
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false
    readonly property real knob: Math.round(22 * root.ui)
    readonly property real groove: Math.round(6 * root.ui)

    implicitWidth: horizontal ? Math.round(220 * root.ui) : knob + leftPadding + rightPadding
    implicitHeight: horizontal ? knob + topPadding + bottomPadding : Math.round(140 * root.ui)
    padding: Math.round(8 * root.ui)
    opacity: enabled ? 1.0 : 0.5

    background: Item {
        Rectangle {
            id: track
            x: control.horizontal ? control.leftPadding : control.leftPadding + (control.availableWidth - width) / 2
            y: control.horizontal ? control.topPadding + (control.availableHeight - height) / 2 : control.topPadding
            width: control.horizontal ? control.availableWidth : control.groove
            height: control.horizontal ? control.groove : control.availableHeight
            radius: control.groove / 2
            color: Qt.alpha(theme.foreground, control.activeFocus ? 0.30 : 0.18)

            Behavior on color { ColorAnimation { duration: 140 } }

            Rectangle {
                width: control.horizontal ? Math.max(height, control.visualPosition * parent.width) : parent.width
                height: control.horizontal ? parent.height : Math.max(width, (1 - control.visualPosition) * parent.height)
                y: control.horizontal ? 0 : parent.height - height
                radius: parent.radius
                color: theme.accent
            }
        }
    }

    handle: Item {
        x: control.horizontal ? control.leftPadding + control.visualPosition * (control.availableWidth - width)
                              : control.leftPadding + (control.availableWidth - width) / 2
        y: control.horizontal ? control.topPadding + (control.availableHeight - height) / 2
                              : control.topPadding + control.visualPosition * (control.availableHeight - height)
        width: control.knob
        height: control.knob

        // The ring that says where the controller is.
        Rectangle {
            anchors.centerIn: parent
            width: parent.width + Math.round(12 * root.ui)
            height: width
            radius: width / 2
            color: Qt.alpha(theme.foreground, 0.22)
            opacity: control.activeFocus ? 1.0 : 0.0
            scale: control.activeFocus ? 1.0 : 0.6

            Behavior on opacity { NumberAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: theme.light ? theme.background : theme.foreground
            border.width: theme.light ? Math.max(1, Math.round(2 * root.ui)) : 0
            border.color: theme.foreground
            scale: control.pressed ? 0.86 : control.activeFocus || control.hovered ? 1.12 : 1.0

            Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
    }

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!firstInFocusChain) {
                let item = nextItemInFocusChain(false);
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if(!sendOutput)
                    event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!lastInFocusChain) {
                let item = nextItemInFocusChain();
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if(!sendOutput)
                    event.accepted = true;
            }
            break;
        }
    }
}
