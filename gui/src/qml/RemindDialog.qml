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
    padding: 28
    background: Rectangle {
        color: theme.surface
        border.color: theme.border
        radius: theme.radius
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
                root.showRemindDialog(qsTr("Sign in to PSN?"), qsTr("Signing in lets consoles register by themselves\nand lets you play away from home without port forwarding.") + "\n\n" + qsTr("You can do this later in Settings, under PlayStation Network."), true, () => root.showPSNTokenDialog(false));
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