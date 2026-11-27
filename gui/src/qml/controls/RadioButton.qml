import QtQuick
import QtQuick.Templates as T

// One choice out of a few: a ring that fills with the accent. The choice in
// focus sits on a solid pill, like every other focused control.
T.RadioButton {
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
    readonly property bool lit: visualFocus

    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: Math.round(44 * root.ui)
    leftPadding: Math.round(12 * root.ui)
    rightPadding: Math.round(20 * root.ui)
    spacing: Math.round(12 * root.ui)
    opacity: enabled ? 1.0 : 0.5

    background: Rectangle {
        radius: height / 2
        color: control.lit ? theme.foreground : control.hovered ? Qt.alpha(theme.foreground, 0.08) : "transparent"

        Behavior on color { ColorAnimation { duration: 140 } }
    }

    indicator: Rectangle {
        x: control.leftPadding
        y: control.topPadding + (control.availableHeight - height) / 2
        width: Math.round(22 * root.ui)
        height: width
        radius: width / 2
        color: "transparent"
        border.width: Math.max(2, Math.round(2 * root.ui))
        border.color: control.lit ? theme.background : control.checked ? theme.accent : theme.muted

        Rectangle {
            anchors.centerIn: parent
            width: parent.width - Math.round(10 * root.ui)
            height: width
            radius: width / 2
            color: control.lit ? theme.background : theme.accent
            scale: control.checked ? (control.down ? 0.8 : 1.0) : 0.0

            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
        }
    }

    contentItem: Text {
        leftPadding: control.indicator.width + control.spacing
        text: control.text
        font: control.font
        color: control.lit ? theme.background : theme.foreground
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!firstInFocusChain) {
                let item = nextItemInFocusChain(false);
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!lastInFocusChain) {
                let item = nextItemInFocusChain();
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Return:
            if (visualFocus) {
                toggle();
                toggled();
            }
            event.accepted = true;
            break;
        }
    }
}
