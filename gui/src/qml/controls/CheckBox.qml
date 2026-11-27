import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

CheckBox {
    id: control

    // A switch rather than a tick box: on is the accent, and the knob slides.
    indicator: Rectangle {
        implicitWidth: Math.round(46 * root.ui)
        implicitHeight: Math.round(26 * root.ui)
        x: control.text ? control.leftPadding : control.leftPadding + (control.availableWidth - width) / 2
        y: control.topPadding + (control.availableHeight - height) / 2
        radius: height / 2
        color: control.checked ? theme.accent : Qt.alpha(theme.foreground, 0.16)
        border.width: control.visualFocus ? Math.max(2, Math.round(2 * root.ui)) : 0
        border.color: theme.foreground
        opacity: control.enabled ? 1.0 : 0.5

        Behavior on color { ColorAnimation { duration: 140 } }

        Rectangle {
            readonly property real gap: Math.round(4 * root.ui)
            // The knob stretches under the finger and springs across.
            width: height + (control.down ? Math.round(6 * root.ui) : 0)
            height: parent.height - 2 * gap
            y: gap
            x: control.checked ? parent.width - width - gap : gap
            radius: height / 2
            color: control.checked ? theme.accentForeground : theme.foreground

            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 140 } }
        }
    }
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
        case Qt.Key_Return:
            if (visualFocus) {
                // toggle() alone changes the switch without telling anyone; most settings
                // save from onToggled, so the confirm button has to say it was toggled.
                toggle();
                toggled();
                clicked();
            }
            event.accepted = true;
            break;
        }
    }
}
