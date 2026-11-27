import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import "controls" as C

import org.streetpea.chiaking

Dialog {
    id: dialog
    property alias text: label.text
    property var remotePlay
    property var callback
    property bool newDialogOpen: false
    property Item restoreFocusItem
    parent: Overlay.overlay
    // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.surface
    Material.foreground: theme.foreground
    x: Math.round((root.width - width) / 2)
    y: Math.round((root.height - height) / 2)
    modal: true
    padding: Math.round(30 * root.ui)
    font.pixelSize: Math.round(17 * root.ui)
    background: Rectangle {
        color: theme.surface
        border.color: theme.border
        radius: Math.round(root.corner * 1.5)
    }
    // It pops up out of a dimmed screen and fades back into it.
    Overlay.modal: Item {
        // The overlay has no size of its own here, so the dim takes the root's.
        Rectangle {
            width: root.width
            height: root.height
            color: Qt.alpha("black", theme.light ? 0.3 : 0.5)
        }

        Behavior on opacity { NumberAnimation { duration: 160 } }
    }
    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 220; easing.type: Easing.OutBack }
        }
    }
    exit: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120 }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.97; duration: 120 }
        }
    }
    onOpened: label.forceActiveFocus(Qt.TabFocusReason)
    onAccepted: {
        newDialogOpen = true;
        restoreFocus();
        callback();
    }
    onRejected: {
        if(dialog.remotePlay)
            Chiaki.settings.remotePlayAsk = false;
        else
            Chiaki.settings.addSteamShortcutAsk = false;
    }
    onClosed: {
        if(newDialogOpen)
            return;
        restoreFocus();
        if(!remotePlay && Chiaki.settings.remotePlayAsk)
        {
            if(!Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId)
                root.showRemindDialog(qsTr("Sign in to PSN?"), qsTr("Signing in lets you register consoles without a code\nand play away from home without port forwarding.") + "\n\n" + qsTr("You can do this later in Settings, under PlayStation Network."), true, () => root.showPSNTokenDialog(false));
            else
                Chiaki.settings.remotePlayAsk = false;
        }
    }

    function restoreFocus() {
        if (restoreFocusItem)
            restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
        label.focus = false;
    }

    Component.onCompleted: {
        header.horizontalAlignment = Text.AlignHCenter;
        header.font.bold = true;
        header.font.pixelSize = Math.round(22 * root.ui);
        // Qt 6.6: Workaround dialog background becoming immediately transparent during close animation
        header.background = null;
    }

    ColumnLayout {
        spacing: 20

        Label {
            id: label
            Keys.onEscapePressed: dialog.reject()
            Keys.onReturnPressed: dialog.accept()
            Keys.onYesPressed: dialog.close()
            // The keyboard's stand-in for the controller's Yes button.
            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_L && !event.modifiers) {
                    dialog.close();
                    event.accepted = true;
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignCenter
            spacing: 20

            C.ActionButton {
                text: qsTr("Yes")
                onClicked: dialog.accept()
                glyph: "cross"
                key: "Enter"
                primary: true
            }

            C.ActionButton {
                text: qsTr("No")
                onClicked: dialog.reject()
                glyph: "moon"
                key: "Esc"
            }

            C.ActionButton {
                text: qsTr("Remind Me Later")
                onClicked: dialog.close()
                glyph: "pyramid"
                key: "L"
            }
        }
    }
}