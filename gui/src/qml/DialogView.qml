import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import "controls" as C

Item {
    id: dialog
    property alias header: headerLabel.text
    property alias title: titleLabel.text
    property alias buttonText: okButton.text
    property alias buttonEnabled: okButton.enabled
    property alias buttonVisible: okButton.visible
    property Item restoreFocusItem
    // One or two sentences on what the dialog is for, shown under the header.
    property string description: ""
    // Hints for keys that work across the whole dialog, as [{ key, pad, glyph, text }].
    property var hints: []
    readonly property Item focusItem: Window.activeFocusItem
    property string focusHelp: ""
    onFocusItemChanged: {
        // A combo box's open list takes the focus; its help stays up meanwhile.
        if (focusItem && focusItem.help !== undefined)
            focusHelp = focusItem.help;
    }
    readonly property string helpText: root.hoverHelp || focusHelp
    default property Item mainItem: null

    signal accepted()
    signal rejected()

    function close() {
        root.closeDialog();
    }

    Keys.onEscapePressed: close()
    Component.onDestruction: root.hoverHelp = ""

    Keys.onMenuPressed: {
        if (okButton.enabled)
            okButton.clicked()
    }

    StackView.onDeactivating: {
        restoreFocusItem = Window.window.activeFocusItem;
    }

    StackView.onActivated: {
        if (!restoreFocusItem) {
            let item = mainItem.nextItemInFocusChain();
            if (item)
                item.forceActiveFocus(Qt.TabFocusReason);
        } else {
            restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
            restoreFocusItem = null;
        }
    }

    onMainItemChanged: {
        if (mainItem) {
            mainItem.parent = contentItem;
            mainItem.anchors.fill = contentItem;
        }
    }

    // The same header as the main view: back on the left, the title, and
    // the dialog's own action on the right.
    Item {
        id: toolBar
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: 60

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
            }
            spacing: 12

            C.ActionButton {
                text: qsTr("Back")
                key: "Esc"
                glyph: "moon"
                outlined: false
                onClicked: {
                    dialog.rejected();
                    dialog.close();
                }
            }

            Label {
                id: titleLabel
                font.bold: true
                font.pixelSize: 18
            }

            Label {
                id: headerLabel
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: theme.muted
                font.pixelSize: 13
            }

        }

        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 1
            color: theme.border
        }
    }

    Label {
        id: descriptionLabel
        anchors {
            top: toolBar.bottom
            topMargin: 20
            horizontalCenter: parent.horizontalCenter
        }
        width: Math.min(parent.width - 48, 760)
        height: visible ? implicitHeight : 0
        visible: dialog.description !== ""
        text: dialog.description
        color: theme.muted
        font.pixelSize: 14
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
    }

    Item {
        id: contentItem
        anchors {
            top: descriptionLabel.visible ? descriptionLabel.bottom : toolBar.bottom
            topMargin: descriptionLabel.visible ? 8 : 0
            left: parent.left
            right: parent.right
            bottom: helpBar.top
        }
    }

    // The dialog's own action sits right under its form, where the eye ends up.
    C.ActionButton {
        id: okButton
        readonly property real formBottom: dialog.mainItem ? dialog.mainItem.childrenRect.y + dialog.mainItem.childrenRect.height : 0
        x: Math.round(contentItem.x + (contentItem.width - width) / 2)
        y: Math.round(contentItem.y + Math.min(contentItem.height - height - 16 * root.ui, formBottom + 32 * root.ui))
        z: 2
        width: Math.max(implicitWidth, Math.round(260 * root.ui))
        implicitHeight: Math.round(50 * root.ui)
        pad: "menu"
        // Accent once it can be used; until then it sits back as an outline.
        primary: enabled
        visible: text !== ""
        onClicked: dialog.accepted()
    }

    // Help for the control in focus or under the pointer, and the dialog's keys.
    Item {
        id: helpBar
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 44

        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            height: 1
            color: theme.border
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 24
                rightMargin: 24
            }
            spacing: 20

            Label {
                Layout.fillWidth: true
                text: dialog.helpText
                color: theme.muted
                font.pixelSize: 13
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.WordWrap
                verticalAlignment: Text.AlignVCenter
            }

            Repeater {
                model: dialog.hints

                RowLayout {
                    required property var modelData
                    spacing: 6

                    C.KeyHint {
                        key: modelData.key || ""
                        pad: modelData.pad || ""
                        glyph: modelData.glyph || ""
                    }

                    Label {
                        text: modelData.text
                        color: theme.muted
                        font.pixelSize: 13
                    }
                }
            }
        }
    }
}
