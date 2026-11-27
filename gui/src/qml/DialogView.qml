import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import "controls" as C

import org.streetpea.chiaking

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
    function holds(item) {
        for (let it = item; it; it = it.parent)
            if (it === dialog)
                return true;
        return false;
    }
    onFocusItemChanged: {
        if (focusItem && StackView.status === StackView.Active)
            root.tick(0);
        // Inside the page the help is the focused control's, or nothing. Outside it (a combo
        // box's open list, a popup) the last help stays up.
        if (focusItem && holds(focusItem))
            focusHelp = focusItem.help !== undefined ? focusItem.help : "";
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
        height: Math.round(64 * root.ui)

        RowLayout {
            anchors {
                fill: parent
                leftMargin: Math.round(Math.max(20 * root.ui, dialog.width * 0.04 - 8 * root.ui))
                rightMargin: Math.round(Math.max(20 * root.ui, dialog.width * 0.04 - 8 * root.ui))
            }
            spacing: Math.round(14 * root.ui)

            C.ActionButton {
                // With a controller in hand, circle goes back as on the console and needs no
                // button. It is there for the mouse and keyboard.
                visible: Chiaki.controllers.length === 0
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
                font.pixelSize: Math.round(22 * root.ui)
            }

            Label {
                id: headerLabel
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: theme.muted
                font.pixelSize: Math.round(15 * root.ui)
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
            topMargin: Math.round(22 * root.ui)
            horizontalCenter: parent.horizontalCenter
        }
        width: Math.min(parent.width - 48, Math.round(760 * root.ui))
        height: visible ? implicitHeight : 0
        visible: dialog.description !== ""
        text: dialog.description
        color: theme.muted
        font.pixelSize: Math.round(15 * root.ui)
        wrapMode: Text.WordWrap
        horizontalAlignment: Text.AlignHCenter
    }

    Item {
        id: contentItem
        anchors {
            top: descriptionLabel.visible ? descriptionLabel.bottom : toolBar.bottom
            topMargin: descriptionLabel.visible ? Math.round(10 * root.ui) : 0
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
        height: Math.round(48 * root.ui)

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
                leftMargin: Math.round(Math.max(24 * root.ui, dialog.width * 0.04))
                rightMargin: Math.round(Math.max(24 * root.ui, dialog.width * 0.04))
            }
            spacing: Math.round(20 * root.ui)

            Label {
                Layout.fillWidth: true
                text: dialog.helpText
                color: theme.muted
                font.pixelSize: Math.round(14 * root.ui)
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.WordWrap
                verticalAlignment: Text.AlignVCenter
            }

            Repeater {
                model: dialog.hints

                RowLayout {
                    required property var modelData
                    spacing: Math.round(8 * root.ui)

                    C.KeyHint {
                        key: modelData.key || ""
                        pad: modelData.pad || ""
                        glyph: modelData.glyph || ""
                    }

                    Label {
                        text: modelData.text
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }
                }
            }
        }
    }
}
