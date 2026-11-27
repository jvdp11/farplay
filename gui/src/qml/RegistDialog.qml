import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

import "controls" as C

DialogView {
    property bool ps5: true
    property alias host: hostField.text
    title: qsTr("Register Console")
    description: ps5 ? qsTr("Pairs chiaki-ng with your console, once. On the PS5, open Settings, System, Remote Play, Link Device to get the 8-digit code. It is valid for five minutes.") : qsTr("Pairs chiaki-ng with your console, once. On the PS4, open Settings, Remote Play Connection Settings, Add Device to get the 8-digit code. It is valid for five minutes.")
    buttonText: qsTr("Register")
    buttonEnabled: hostField.text.trim() && pin.acceptableInput && cpin.acceptableInput && (!onlineId.visible || onlineId.text.trim()) && (!accountId.visible || accountId.text.trim())
    StackView.onActivated: {
        if(Chiaki.settings.psnAccountId)
            accountId.text = Chiaki.settings.psnAccountId
    }
    onAccepted: {
        let psnId = onlineId.visible ? onlineId.text.trim() : signedInAccount.visible ? Chiaki.settings.psnAccountId : accountId.text.trim();
        let registerOk = Chiaki.registerHost(hostField.text.trim(), psnId, pin.text.trim(), cpin.text.trim(), hostField.text.trim() == "255.255.255.255", consoleButtons.checkedButton.target, function(msg, ok, done) {
            if (!done)
                logArea.text += msg + "\n";
            else
                logDialog.standardButtons = Dialog.Close;
        });
        if (registerOk) {
            logArea.text = "";
            logDialog.open();
        }
    }

    Item {
        GridLayout {
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 20
            }
            columns: 2
            rowSpacing: 10
            columnSpacing: 20

            Label {
                Layout.alignment: Qt.AlignRight
                text: qsTr("Console Address")
            }

            C.TextField {
                id: hostField
                help: qsTr("The console's IP address or hostname. It is filled in for consoles found on this network.")
                echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                Layout.preferredWidth: 400
                firstInFocusChain: true
            }

            Label {
                Layout.alignment: Qt.AlignRight
                text: qsTr("PSN Online ID")
                visible: onlineId.visible
            }

            C.TextField {
                id: onlineId
                help: qsTr("Your PSN name exactly as shown on your profile. Older PS4 software registers with the name instead of the account ID.")
                echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                visible: ps4_7.checked
                placeholderText: qsTr("your PSN name, case-sensitive")
                Layout.preferredWidth: 400
            }

            Label {
                Layout.alignment: Qt.AlignRight
                text: signedInAccount.visible ? qsTr("PSN Account") : qsTr("PSN Account ID")
                visible: !ps4_7.checked
            }

            // Signed in: the account is known, so show who it is rather than its raw ID.
            RowLayout {
                id: signedInAccount
                visible: !ps4_7.checked && Chiaki.settings.psnAccountId !== "" && Chiaki.settings.psnOnlineId !== ""
                Layout.preferredWidth: 400
                Layout.preferredHeight: hostField.height
                spacing: Math.round(10 * root.ui)

                Label {
                    text: Chiaki.settings.streamerMode ? qsTr("hidden") : Chiaki.settings.psnOnlineId
                    font.bold: true
                }

                Label {
                    Layout.fillWidth: true
                    text: qsTr("signed in")
                    color: theme.muted
                    font.pixelSize: Math.round(14 * root.ui)
                }
            }

            C.TextField {
                id: accountId
                help: qsTr("The hidden ID of your PSN account, not your name. Sign In fetches it from PlayStation; Look Up finds it from a public PSN name.")
                visible: !ps4_7.checked && !signedInAccount.visible
                echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                placeholderText: qsTr("Account ID")
                Layout.preferredWidth: 400 - loginButton.width - 10
                KeyNavigation.priority: {
                    if(readOnly)
                        KeyNavigation.BeforeItem
                    else
                        KeyNavigation.AfterItem
                }
                KeyNavigation.up: hostField
                KeyNavigation.right: loginButton
                KeyNavigation.down: pin

                C.Button {
                    id: loginButton
                    help: qsTr("Sign in to PlayStation in a browser to fetch your account ID. chiaki-ng never sees your password.")
                    anchors {
                        left: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: 10
                    }
                    text: qsTr("Sign In")
                    onClicked: stack.push(psnLoginDialogComponent, {login: true, callback: (id) => accountId.text = id})
                    visible: !Chiaki.settings.psnAccountId
                    Material.roundedScale: theme.radius
                    KeyNavigation.priority: KeyNavigation.BeforeItem
                    KeyNavigation.up: hostField
                    KeyNavigation.left: accountId
                    KeyNavigation.right: lookupButton
                    KeyNavigation.down: pin
                }
                C.Button {
                    id: lookupButton
                    help: qsTr("Find the account ID from a PSN name. Works only if the profile is public.")
                    anchors {
                        left: loginButton.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: 10
                    }
                    text: qsTr("Look Up")
                    onClicked: stack.push(psnLoginDialogComponent, {login: false, callback: (id) => accountId.text = id})
                    visible: !Chiaki.settings.psnAccountId
                    Material.roundedScale: theme.radius
                    KeyNavigation.up: hostField
                    KeyNavigation.priority: KeyNavigation.BeforeItem
                    KeyNavigation.left: loginButton
                    KeyNavigation.right: lookupButton
                    KeyNavigation.down: pin
                }
            }

            Label {
                Layout.alignment: Qt.AlignRight
                text: qsTr("Link Code")
            }

            C.TextField {
                id: pin
                help: qsTr("The 8-digit code the console shows under Link Device. Enter it without the space.")
                validator: RegularExpressionValidator { regularExpression: /[0-9]{8}/ }
                Layout.preferredWidth: 400
                echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                KeyNavigation.priority: {
                    if(readOnly)
                        KeyNavigation.BeforeItem
                    else
                        KeyNavigation.AfterItem
                }
                KeyNavigation.up: accountId
            }

            Label {
                Layout.alignment: Qt.AlignRight
                text: qsTr("Console Login PIN (optional)")
            }

            C.TextField {
                id: cpin
                help: qsTr("Only if your console account asks for a 4-digit PIN at sign-in. chiaki-ng then enters it for you.")
                echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                validator: RegularExpressionValidator { regularExpression: /^$|[0-9]{4}/ }
                Layout.preferredWidth: 400
            }

            Label {
                Layout.alignment: Qt.AlignRight
                text: qsTr("Console")
            }

            ColumnLayout {
                spacing: 0

                C.RadioButton {
                    id: ps4_7
                    property int target: 800
                    text: qsTr("PS4, system software below 7.0")
                }

                C.RadioButton {
                    id: ps4_75
                    property int target: 900
                    text: qsTr("PS4, system software 7.0 to 7.5")
                }

                C.RadioButton {
                    id: ps4_8
                    property int target: 1000
                    text: qsTr("PS4, system software 8.0 or later")
                    checked: !ps5
                }

                C.RadioButton {
                    id: ps5_0
                    property int target: 1000100
                    lastInFocusChain: true
                    text: qsTr("PS5")
                    checked: ps5
                }
            }
        }

        ButtonGroup {
            id: consoleButtons
            buttons: [ps4_7, ps4_75, ps4_8, ps5_0]
        }

        Item {
            Dialog {
                id: logDialog
                parent: Overlay.overlay
                // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
                Material.theme: theme.light ? Material.Light : Material.Dark
                Material.accent: theme.accent
                Material.background: theme.surface
                Material.foreground: theme.foreground
                x: Math.round((root.width - width) / 2)
                y: Math.round((root.height - height) / 2)
                title: qsTr("Register Console")
                modal: true
                closePolicy: Popup.NoAutoClose
                standardButtons: Dialog.Cancel
                Material.roundedScale: theme.radius
                onOpened: logArea.forceActiveFocus(Qt.TabFocusReason)
                onClosed: stack.pop();

                Flickable {
                    id: logFlick
                    implicitWidth: 600
                    implicitHeight: 400
                    clip: true
                    contentWidth: logArea.contentWidth
                    contentHeight: logArea.contentHeight
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: ScrollBar {
                        id: logScrollbar
                        policy: ScrollBar.AlwaysOn
                        visible: logFlick.contentHeight > logFlick.implicitHeight
                    }

                    Label {
                        id: logArea
                        width: logFlick.width
                        wrapMode: TextEdit.Wrap
                        Keys.onReturnPressed: if (logDialog.standardButtons == Dialog.Close) logDialog.close()
                        Keys.onEscapePressed: logDialog.close()
                        Keys.onPressed: (event) => {
                            switch (event.key) {
                            case Qt.Key_Up:
                                if(logScrollbar.position > 0.001)
                                    logFlick.flick(0, 500);
                                event.accepted = true;
                                break;
                            case Qt.Key_Down:
                                if(logScrollbar.position < 1.0 - logScrollbar.size - 0.001)
                                    logFlick.flick(0, -500);
                                event.accepted = true;
                                break;
                            }
                        }
                    }
                }
            }
        }

        Component {
            id: psnLoginDialogComponent
            PSNLoginDialog { }
        }
    }
}
