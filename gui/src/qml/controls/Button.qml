import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

Button {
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
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false

    // Flat and squared like the rest of the interface; the focused button
    // takes the accent, which is how a controller shows where you are.
    readonly property bool lit: visualFocus || highlighted
    flat: true
    topInset: 0
    bottomInset: 0
    leftPadding: Math.round(24 * root.ui)
    rightPadding: Math.round(24 * root.ui)
    implicitHeight: Math.round(44 * root.ui)
    opacity: enabled ? 1.0 : 0.4
    scale: down ? 0.96 : 1.0

    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    background: Rectangle {
        radius: height / 2
        color: control.lit ? theme.foreground : control.down ? theme.border : control.hovered ? theme.surface : Qt.alpha(theme.surface, 0.6)
        border.width: control.lit ? 0 : 1
        border.color: theme.border

        Behavior on color { ColorAnimation { duration: 120 } }
    }

    contentItem: Label {
        text: control.text
        font: control.font
        color: control.lit ? theme.background : theme.foreground
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    Component.onDestruction: {
        if (help && root.hoverHelp === help)
            root.hoverHelp = "";
        if (visualFocus) {
            let item = nextItemInFocusChain();
            if (item)
                item.forceActiveFocus(Qt.TabFocusReason);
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
        case Qt.Key_Return:
            if (visualFocus) {
                clicked();
            }
            event.accepted = true;
            break;
        }
    }
}
