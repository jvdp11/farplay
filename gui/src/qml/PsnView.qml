import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import "controls" as C

import org.streetpea.chiaking

Rectangle {
    id: view
    property bool allowClose: false
    property bool cancelling: false
    property bool textVisible: true
    property bool registOnly: false
    property list<Item> restoreFocusItems
    color: "transparent"

    StackView.onActivated: infoLabel.visible = false

    function stop() {
        if (!allowClose)
            return;
        allowClose = false;
        cancelling = true;
        infoLabel.text = qsTr("Cancelling…");
        Chiaki.psnCancel(false);
    }

    function grabInput(item) {
        Chiaki.window.grabInput();
        restoreFocusItems.push(Window.window.activeFocusItem);
        if (item)
            item.forceActiveFocus(Qt.TabFocusReason);
    }

    function releaseInput() {
        Chiaki.window.releaseInput();
        let item = restoreFocusItems.pop();
        if (item && item.visible)
            item.forceActiveFocus(Qt.TabFocusReason);
    }

    Keys.onEscapePressed: view.stop()

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: view.stop()
    }

    MouseArea {
        anchors.fill: parent
        enabled: view.allowClose
        acceptedButtons: Qt.RightButton
        onClicked: view.stop()
    }

    Item {
        anchors.fill: parent

        // The wheel, what is going on under it, and the way out under that.
        C.Spinner {
            id: spinner
            anchors {
                centerIn: parent
                verticalCenterOffset: -Math.round(60 * root.ui)
            }
            width: Math.round(84 * root.ui)
            height: width
            running: view.visible && !errorTitleLabel.visible
            opacity: errorTitleLabel.visible ? 0.0 : 1.0

            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        Label {
            id: infoLabel
            anchors {
                top: spinner.bottom
                horizontalCenter: spinner.horizontalCenter
                topMargin: Math.round(36 * root.ui)
            }
            width: Math.min(implicitWidth, view.width - Math.round(96 * root.ui))
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            opacity: textVisible ? 1.0: 0.0
            visible: opacity
            text: qsTr("Reaching your console through PSN…")
            font.pixelSize: Math.round(26 * root.ui)
            font.bold: true
            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        Row {
            id: closeMessageLabel
            anchors {
                top: infoLabel.bottom
                horizontalCenter: spinner.horizontalCenter
                topMargin: Math.round(22 * root.ui)
            }
            spacing: Math.round(10 * root.ui)
            opacity: (textVisible && !cancelling) ? 1.0: 0.0
            visible: opacity

            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Press")
                color: theme.muted
            }
            C.KeyHint {
                anchors.verticalCenter: parent.verticalCenter
                glyph: "moon"
                key: "Esc"
                color: theme.foreground
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: (registOnly ? qsTr("to cancel the registration") : qsTr("to cancel the connection"))
                color: theme.muted
            }
        }

        Label {
            id: errorTitleLabel
            anchors {
                bottom: spinner.verticalCenter
                horizontalCenter: spinner.horizontalCenter
            }
            font.pixelSize: Math.round(26 * root.ui)
            font.bold: true
            visible: text
            onVisibleChanged: {
                if (visible) {
                    textVisible = false
                    view.allowClose = false
                    view.grabInput(errorTitleLabel)
                }
            }
            Keys.onReturnPressed: root.showMainView()
            Keys.onEscapePressed: root.showMainView()
        }

        Label {
            id: errorTextLabel
            anchors {
                top: errorTitleLabel.bottom
                horizontalCenter: errorTitleLabel.horizontalCenter
                topMargin: Math.round(12 * root.ui)
            }
            horizontalAlignment: Text.AlignHCenter
            color: theme.muted
            font.pixelSize: Math.round(18 * root.ui)
        }
    }

    Timer {
        id: closeTimer
        interval: 1500
        running: true
        onTriggered: {
            view.allowClose = true
            infoLabel.visible = infoLabel.opacity
        }
    }

    Timer {
        id: failTimer
        interval: 2000
        running: false
        onTriggered: root.showMainView()
    }

    Dialog {
        id: sessionPinDialog
        parent: Overlay.overlay
        // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
        Material.theme: theme.light ? Material.Light : Material.Dark
        Material.accent: theme.accent
        Material.background: theme.surface
        Material.foreground: theme.foreground
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        title: qsTr("Console Login PIN")
        modal: true
        closePolicy: Popup.NoAutoClose
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAboutToShow: {
            standardButton(Dialog.Ok).enabled = Qt.binding(function() {
                return pinField.acceptableInput;
            });
            textVisible = false
            view.grabInput(pinField);
        }
        onClosed: {
            textVisible = true
            view.releaseInput()
        }
        onAccepted: Chiaki.enterPin(pinField.text)
        onRejected: Chiaki.stopSession(false)
        Material.roundedScale: root.corner

        C.InputField {
            id: pinField
            echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
            implicitWidth: 200
            validator: RegularExpressionValidator { regularExpression: /[0-9]{4}/ }
            Keys.onReturnPressed: {
                if(sessionPinDialog.standardButton(Dialog.Ok).enabled)
                    sessionPinDialog.standardButton(Dialog.Ok).clicked()
            }
        }
    }

    Connections {
        target: Chiaki

        function onConnectStateChanged() 
        {
            switch(Chiaki.connectState)
            {
                case Chiaki.PsnConnectState.LinkingConsole:
                    infoLabel.text = registOnly ? qsTr("Registering the console…") : qsTr("Linking with the console…")
                    view.allowClose = false
                    break
                case Chiaki.PsnConnectState.RegisteringConsole:
                    view.registOnly = true;
                    break
                case Chiaki.PsnConnectState.RegistrationFinished:
                    infoLabel.text = qsTr("Console registered")
                    failTimer.restart()
                    break
                case Chiaki.PsnConnectState.DataConnectionStart:
                    infoLabel.text = qsTr("Linked. Opening the connection…")
                    view.allowClose = true
                    break
                case Chiaki.PsnConnectState.DataConnectionFinished:
                    view.allowClose = false
                    break
                case Chiaki.PsnConnectState.ConnectFailed:
                    if(!cancelling)
                        infoLabel.text = qsTr("The connection through PSN failed.")
                    failTimer.running = true
                    break
                case Chiaki.PsnConnectState.ConnectFailedStart:
                    if(!cancelling)
                        infoLabel.text = qsTr("PSN couldn't reach your console. Please try again.")
                    failTimer.running = true
                    break
                case Chiaki.PsnConnectState.ConnectFailedConsoleUnreachable:
                    if(!cancelling)
                        infoLabel.text = qsTr("Connected, but the console doesn't answer. This network type is probably not supported.")
                    failTimer.running = true
                    break
                case Chiaki.PsnConnectState.WaitingForInternet:
                    infoLabel.text = qsTr("Connecting to PSN…")
                    break
            }
        }

        function onSessionChanged() 
        {
            if (!Chiaki.session) {
                if (errorTitleLabel.text)
                    failTimer.start();
                else if(!failTimer.running)
                    root.showMainView();
            }
        }

        function onSessionError(title, text)
        {
            errorTitleLabel.text = title;
            errorTextLabel.text = text;
            closeTimer.start();
        }

        function onSessionPinDialogRequested() 
        {
            if (sessionPinDialog.opened)
                return;
            sessionPinDialog.open();
        }
    }
}
