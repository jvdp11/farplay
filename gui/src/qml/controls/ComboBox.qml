import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

ComboBox {
    id: control
    implicitHeight: Math.round(46 * root.ui)
    topInset: 0
    bottomInset: 0

    // A flat field; the one in focus takes the accent.
    background: Rectangle {
        radius: root.corner
        color: Qt.alpha(theme.surface, control.hovered || control.activeFocus ? 0.95 : 0.7)
        border.width: control.activeFocus ? Math.max(2, Math.round(2 * root.ui)) : 1
        border.color: control.activeFocus ? theme.foreground : theme.border
        opacity: control.enabled ? 1.0 : 0.5

        Behavior on border.color { ColorAnimation { duration: 120 } }
        Behavior on color { ColorAnimation { duration: 120 } }
    }
    // The list opens under the field, in the same flat style.
    delegate: ItemDelegate {
        id: option
        required property var model
        required property int index
        width: ListView.view ? ListView.view.width : control.width
        height: Math.round(44 * root.ui)
        highlighted: control.highlightedIndex === index
        padding: 0
        font.pixelSize: control.popup.font.pixelSize
        text: control.textRole ? (Array.isArray(control.model) ? control.model[index][control.textRole] : model[control.textRole]) : (model.modelData !== undefined ? model.modelData : control.textAt(index))

        background: Rectangle {
            color: option.highlighted ? theme.foreground : option.hovered ? Qt.alpha(theme.foreground, 0.08) : "transparent"
        }

        contentItem: Label {
            leftPadding: Math.round(16 * root.ui)
            rightPadding: Math.round(16 * root.ui)
            text: option.text
            font: option.font
            color: option.highlighted ? theme.background : theme.foreground
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    popup: Popup {
        y: control.height + Math.round(4 * root.ui)
        width: control.width
        height: Math.min(contentItem.implicitHeight + 2, control.Window.height - topMargin - bottomMargin)
        topMargin: Math.round(12 * root.ui)
        bottomMargin: Math.round(12 * root.ui)
        padding: 1
        font.pixelSize: control.font.pixelSize

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 120 }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 100 }
        }

        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.delegateModel
            currentIndex: control.highlightedIndex
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            ScrollIndicator.vertical: ScrollIndicator {}
        }

        background: Rectangle {
            radius: root.corner
            color: theme.surface
            border.color: theme.border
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
    implicitContentWidthPolicy: ComboBox.WidestText

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!popup.visible) {
                let item = nextItemInFocusChain(false);
                if (!firstInFocusChain && item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!popup.visible) {
                let item = nextItemInFocusChain();
                if (!lastInFocusChain && item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Return:
            if (popup.visible) {
                activated(highlightedIndex);
                popup.close();
            } else {
                popup.open();
            }
            event.accepted = true;
            break;
        }
    }

    Keys.onReleased: (event) => {
        if (event.key == Qt.Key_Return)
            event.accepted = true;
    }
}
