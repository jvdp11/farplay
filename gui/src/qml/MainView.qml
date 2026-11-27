import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import "controls" as C

import org.streetpea.chiaking

Pane {
    padding: 0
    id: consolePane
    StackView.onActivated: {
        forceActiveFocus(Qt.TabFocusReason);
        if (lookView && !root.initialAsk) {
            root.initialAsk = true;
            if (lookView === "settings")
                root.showSettingsDialog();
            else if (lookView === "confirm")
                root.showConfirmDialog(qsTr("Delete Console"), qsTr("Are you sure you want to delete this console?"), () => {});
            else if (lookView === "remind")
                root.showRemindDialog(qsTr("Remote Play via PSN"), qsTr("Would you like to connect to PSN?"), true, () => {});
            else if (lookView === "manual")
                root.showManualHostDialog();
            return;
        }
        if(!Chiaki.autoConnect && !root.initialAsk && !Chiaki.window.directStream)
        {
            root.initialAsk = true;
            if(Chiaki.settings.addSteamShortcutAsk && (typeof Chiaki.createSteamShortcut === "function"))
                root.showRemindDialog(qsTr("Official Steam artwork + controller layout"), qsTr("Would you like to either create a new non-Steam game for chiaki-ng\nor update an existing non-Steam game with the official artwork and controller layout?") + "\n\n" + qsTr("(Note: If you select no now and want to do this later, click the button or press R3 from the main menu.)"), false, () => root.showSteamShortcutDialog(true));
            else if(Chiaki.settings.remotePlayAsk)
            {
                if(!Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId)
                    root.showRemindDialog(qsTr("Remote Play via PSN"), qsTr("Would you like to connect to PSN?\nThis enables:\n- Automatic registration\n- Playing outside of your home network without port forwarding?") + "\n\n" + qsTr("(Note: If you select no now and want to do this later, go to the Config section of the settings.)"), true, () => root.showPSNTokenDialog(false));
                else
                    Chiaki.settings.remotePlayAsk = false;
            }
        }
    }
    Keys.onUpPressed: {
        if(hostsView.currentItem && hostsView.currentItem.visible)
        {
            hostsView.decrementCurrentIndex()
            while(!hostsView.currentItem.visible)
                hostsView.decrementCurrentIndex()
        }
    }
    Keys.onDownPressed: {
        if(hostsView.currentItem && hostsView.currentItem.visible)
        {
            hostsView.incrementCurrentIndex()
            while(!hostsView.currentItem.visible)
                 hostsView.incrementCurrentIndex()
        }
    }
    Keys.onMenuPressed: settingsButton.clicked()
    Keys.onReturnPressed: if (hostsView.currentItem) hostsView.currentItem.connectToHost()
    Keys.onYesPressed: if (hostsView.currentItem) hostsView.currentItem.wakeUpHost()
    Keys.onNoPressed: if (hostsView.currentItem) hostsView.currentItem.deleteHost()
    Keys.onEscapePressed: root.showConfirmDialog(qsTr("Quit"), qsTr("Are you sure you want to quit?"), () => Qt.quit())
    Keys.onPressed: (event) => {
        if (event.modifiers)
            return;
        switch (event.key) {
        case Qt.Key_PageUp:
            if (hostsView.currentItem) hostsView.currentItem.setConsolePin();
            event.accepted = true;
            break;
        case Qt.Key_PageDown:
            if (Chiaki.settings.psnAuthToken) Chiaki.refreshPsnToken();
            event.accepted = true;
            break;
        case Qt.Key_F1:
            if (typeof Chiaki.createSteamShortcut === "function") root.showSteamShortcutDialog(false);
            event.accepted = true;
            break;
        case Qt.Key_F2:
            root.showManualHostDialog();
            event.accepted = true;
            break;
        // A keyboard has no Yes, No, or Menu key, so the controller's actions
        // get a letter each.
        case Qt.Key_W:
            if (hostsView.currentItem) hostsView.currentItem.wakeUpHost();
            event.accepted = true;
            break;
        case Qt.Key_Delete:
            if (hostsView.currentItem) hostsView.currentItem.deleteHost();
            event.accepted = true;
            break;
        case Qt.Key_P:
            if (hostsView.currentItem) hostsView.currentItem.setConsolePin();
            event.accepted = true;
            break;
        case Qt.Key_S:
            settingsButton.clicked();
            event.accepted = true;
            break;
        }
    }

    readonly property int visibleHosts: {
        let n = 0;
        for (let i = 0; i < Chiaki.hosts.length; ++i)
            if (Chiaki.hosts[i].display)
                ++n;
        return n;
    }
    readonly property int listWidth: Math.min(width - 48, 980)

    // Header: the app's name, and everything that isn't about one console.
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
                leftMargin: 24
                rightMargin: 16
            }
            spacing: 8

            Label {
                text: "chiaki-ng"
                font.pixelSize: 18
                font.bold: true
            }

            Label {
                Layout.leftMargin: 6
                text: qsTr("Remote Play")
                color: theme.muted
            }

            Item { Layout.fillWidth: true }

            C.ActionButton {
                text: qsTr("Refresh PSN")
                key: "PgDn"
                padIcon: "qrc:/icons/r1.svg"
                outlined: false
                visible: Chiaki.settings.psnAuthToken
                onClicked: Chiaki.refreshPsnToken()
            }

            C.ActionButton {
                text: qsTr("Steam Shortcut")
                key: "F1"
                padIcon: "qrc:/icons/l3.svg"
                outlined: false
                visible: typeof Chiaki.createSteamShortcut === "function"
                onClicked: root.showSteamShortcutDialog(false)
            }

            C.ActionButton {
                text: qsTr("Add Console")
                key: "F2"
                padIcon: "qrc:/icons/r3.svg"
                outlined: false
                onClicked: root.showManualHostDialog()
            }

            C.ActionButton {
                id: settingsButton
                text: qsTr("Settings")
                key: "S"
                padIcon: "qrc:/icons/options.svg"
                outlined: false
                onClicked: root.showSettingsDialog()
            }

            C.ActionButton {
                text: qsTr("Quit")
                key: "Esc"
                outlined: false
                onClicked: Qt.quit()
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
        id: listTitle
        anchors {
            top: toolBar.bottom
            topMargin: 28
            horizontalCenter: parent.horizontalCenter
        }
        width: consolePane.listWidth
        visible: consolePane.visibleHosts > 0
        text: qsTr("Consoles")
        color: theme.muted
        font.pixelSize: 13
        font.bold: true
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 1.2
    }

    ListView {
        id: hostsView
        keyNavigationWraps: true
        anchors {
            top: listTitle.bottom
            topMargin: 12
            bottom: statusBar.top
            bottomMargin: 12
            horizontalCenter: parent.horizontalCenter
        }
        width: consolePane.listWidth
        clip: true
        model: Chiaki.hosts
        onCountChanged: {
            if(!hostsView.currentItem)
                hostsView.incrementCurrentIndex();
            if(!hostsView.currentItem)
                return;
            if(!hostsView.currentItem.visible)
            {
                for(let i = 0; i < hostsView.count; i++)
                {
                    hostsView.incrementCurrentIndex()
                    if(hostsView.currentItem.visible)
                    {
                        break;
                    }
                }
            }
        }
        delegate: ItemDelegate {
            visible: modelData.display
            id: delegate
            width: ListView.view ? ListView.view.width : 0
            height: modelData.display ? 108 : 0
            highlighted: ListView.isCurrentItem
            padding: 0
            onClicked: {
                ListView.view.currentIndex = index;
                connectToHost();
            }

            readonly property bool standby: modelData.state === "standby"
            readonly property bool ready: modelData.state === "ready"
            readonly property bool canWake: modelData.registered && !modelData.duid && !modelData.discovered
            readonly property bool canRemove: modelData.manual || (modelData.discovered && !modelData.registered)
            readonly property string statusText: {
                if (modelData.duid)
                    return modelData.discovered ? qsTr("Automatic registration available") : qsTr("Remote via PSN");
                if (ready)
                    return modelData.app ? qsTr("Playing %1").arg(modelData.app) : qsTr("Ready");
                if (standby)
                    return qsTr("Rest mode");
                return qsTr("Not seen on this network");
            }
            readonly property color statusColor: modelData.duid ? theme.colors.blue
                                               : ready ? theme.colors.green
                                               : standby ? theme.colors.orange
                                               : theme.muted

            function connectToHost() {
                if(modelData.discovered)
                    Chiaki.connectToHost(index, modelData.name);
                else
                    Chiaki.connectToHost(index);
            }

            function wakeUpHost() {
                if(!modelData.discovered && !modelData.duid)
                    Chiaki.wakeUpHost(index);
            }

            function deleteHost() {
                if (modelData.manual)
                    root.showConfirmDialog(qsTr("Delete Console"), qsTr("Are you sure you want to delete this console?"), () => {Chiaki.deleteHost(index)});
                        
                else if (modelData.discovered && !modelData.registered)
                    root.showConfirmDialog(qsTr("Hide Console"), qsTr("Are you sure you want to hide this console?") + "\n\n" + qsTr("Note: You can unhide from the Consoles section of the Settings under Hidden Consoles"), () => Chiaki.hideHost(modelData.mac, modelData.name));

            }

            function setConsolePin() {
                root.showConsolePinDialog(index);
            }

            background: Rectangle {
                anchors {
                    fill: parent
                    topMargin: 4
                    bottomMargin: 4
                }
                radius: theme.radius
                color: delegate.highlighted || delegate.hovered ? theme.surface : "transparent"
                border.width: delegate.highlighted ? 2 : 1
                border.color: delegate.highlighted ? theme.accent : theme.border
            }

            contentItem: RowLayout {
                spacing: 20

                // The console drawings are dark, so they sit on a lighter tile.
                Rectangle {
                    Layout.leftMargin: 20
                    implicitWidth: 72
                    implicitHeight: 72
                    radius: theme.radius
                    color: theme.light ? theme.surface : Qt.alpha(theme.foreground, 0.16)

                    Image {
                        anchors.centerIn: parent
                        width: 56
                        height: 56
                        fillMode: Image.PreserveAspectFit
                        source: "image://svg/console-ps" + (modelData.ps5 ? "5" : "4") + (delegate.standby ? "#light_standby" : "#light_on")
                        sourceSize: Qt.size(width, height)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    RowLayout {
                        spacing: 10

                        Label {
                            text: modelData.name || modelData.address || qsTr("Console")
                            font.pixelSize: 18
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Label {
                            text: modelData.ps5 ? "PS5" : "PS4"
                            visible: modelData.ps5 !== undefined
                            color: theme.muted
                            font.pixelSize: 12
                            font.bold: true
                        }
                    }

                    RowLayout {
                        spacing: 8

                        Rectangle {
                            implicitWidth: 8
                            implicitHeight: 8
                            radius: 4
                            color: delegate.statusColor
                        }

                        Label {
                            text: delegate.statusText
                            color: delegate.statusColor
                            font.pixelSize: 14
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        color: theme.muted
                        font.pixelSize: 13
                        elide: Text.ElideRight
                        text: {
                            let parts = [];
                            if (modelData.address)
                                parts.push(Chiaki.settings.streamerMode ? qsTr("address hidden") : modelData.address);
                            if (modelData.mac)
                                parts.push(Chiaki.settings.streamerMode ? qsTr("ID hidden") : modelData.mac);
                            parts.push(modelData.registered ? qsTr("registered") : qsTr("not registered"));
                            if (modelData.manual)
                                parts.push(qsTr("added by address"));
                            if (modelData.titleId)
                                parts.push(modelData.titleId);
                            return parts.join("  ·  ");
                        }
                    }
                }

                // What this console can do; shown for the selected one, so the
                // list stays calm.
                RowLayout {
                    Layout.rightMargin: 20
                    spacing: 8
                    visible: delegate.highlighted

                    C.ActionButton {
                        text: modelData.manual ? qsTr("Delete") : qsTr("Hide")
                        key: "Del"
                        glyph: "box"
                        visible: delegate.canRemove
                        onClicked: delegate.deleteHost()
                    }

                    C.ActionButton {
                        text: qsTr("PIN")
                        key: "P"
                        padIcon: "qrc:/icons/l1.svg"
                        visible: modelData.registered
                        onClicked: delegate.setConsolePin()
                    }

                    C.ActionButton {
                        text: qsTr("Wake")
                        key: "W"
                        glyph: "pyramid"
                        visible: delegate.canWake
                        onClicked: delegate.wakeUpHost()
                    }

                    C.ActionButton {
                        text: modelData.registered || modelData.duid ? qsTr("Connect") : qsTr("Register")
                        key: "Enter"
                        glyph: "cross"
                        primary: true
                        onClicked: delegate.connectToHost()
                    }
                }
            }
        }
    }

    // Nothing to list yet: say why, and what to do about it.
    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(consolePane.listWidth, 560)
        spacing: 14
        visible: consolePane.visibleHosts === 0

        Image {
            Layout.alignment: Qt.AlignHCenter
            source: "qrc:/icons/chiaking-logo-white.svg"
            sourceSize: Qt.size(120, 120)
            opacity: theme.light ? 0.0 : 0.25
            visible: !theme.light
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: Chiaki.discoveryEnabled ? qsTr("Looking for consoles…") : qsTr("No consoles yet")
            font.pixelSize: 22
            font.bold: true
        }

        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: theme.muted
            text: Chiaki.discoveryEnabled
                ? qsTr("A PS5 or PS4 on this network shows up here by itself once it is on or in rest mode, with Remote Play enabled in its settings.")
                : qsTr("Discovery is off, so consoles on this network are not found. Turn it on below, or add a console by its address.")
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 8
            spacing: 10

            C.ActionButton {
                text: qsTr("Add Console by Address")
                key: "F2"
                padIcon: "qrc:/icons/r3.svg"
                primary: true
                onClicked: root.showManualHostDialog()
            }

            C.ActionButton {
                text: qsTr("Sign in to PSN")
                visible: !Chiaki.settings.psnAuthToken
                onClicked: root.showPSNTokenDialog(false)
            }
        }
    }

    // Status line: discovery, and the version.
    Item {
        id: statusBar
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 40

        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
            height: 1
            color: theme.border
        }

        AbstractButton {
            id: discoveryToggle
            anchors {
                left: parent.left
                leftMargin: 24
                verticalCenter: parent.verticalCenter
            }
            focusPolicy: Qt.NoFocus
            checkable: true
            checked: Chiaki.discoveryEnabled
            onToggled: Chiaki.discoveryEnabled = !Chiaki.discoveryEnabled

            contentItem: RowLayout {
                spacing: 8

                Rectangle {
                    implicitWidth: 8
                    implicitHeight: 8
                    radius: 4
                    color: Chiaki.discoveryEnabled ? theme.colors.green : theme.muted
                }

                Label {
                    text: Chiaki.discoveryEnabled ? qsTr("Discovery on") : qsTr("Discovery off")
                    color: discoveryToggle.hovered ? theme.foreground : theme.muted
                    font.pixelSize: 13
                }
            }
        }

        Label {
            anchors {
                right: parent.right
                rightMargin: 24
                verticalCenter: parent.verticalCenter
            }
            text: Qt.application.version
            color: theme.muted
            font.pixelSize: 13
        }
    }
}
