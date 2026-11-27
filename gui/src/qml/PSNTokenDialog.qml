import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

import "controls" as C

DialogView {
    id: dialog
    property var psnurl
    property var expired
    property bool closing: false
    title: {
        if(expired)
            qsTr("Sign in to PSN Again")
        else
            qsTr("Sign in to PSN")
    }
    description: qsTr("Signing in lets you register consoles without a code and play away from home without port forwarding. You sign in on PlayStation's own page; Farplay only keeps the token it hands back.")
    buttonText: qsTr("Finish")
    buttonEnabled: url.text.trim()
    buttonVisible: false
    onAccepted: {
        logDialog.open()
        Chiaki.initPsnAuth(url.text.trim(), function(msg, ok, done) {
            if(ok)
                Chiaki.settings.remotePlayAsk = false;
            if (!done)
                logArea.text += msg + "\n";
            else
            {
                logArea.text += msg + "\n";
                logDialog.finished = true;
            }
        });
    }
    StackView.onActivated: {
        Chiaki.settings.remotePlayAsk = true;
        nativeTokenForm.visible = true;
        nativeTokenForm.forceActiveFocus(Qt.TabFocusReason);
        if(Qt.platform.os == "linux" || Qt.platform.os == "osx")
            extBrowserButton.clicked();
    }
    function close() {
        if(webView.web)
        {
            dialog.closing = true;
            if(Chiaki.settings.remotePlayAsk)
                reloadTimer.start();
            else
                cacheClearTimer.start();
        }
        else
            root.closeDialog();
    }

    Item {
        Item {
            id: nativeTokenForm
            visible: false
            Keys.onPressed: (event) => {
                if (event.modifiers)
                    return;
                switch (event.key) {
                case Qt.Key_PageUp:
                    reloadButton.clicked();
                    event.accepted = true;
                    break;
                case Qt.Key_PageDown:
                    extBrowserButton.clicked();
                    event.accepted = true;
                    break;
                }
            }
            anchors.fill: parent
            // Reload on the left, how far the page has loaded, and the way out to your own browser.
            Item {
                id: psnTokenToolbar
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                height: Math.round(70 * root.ui)

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Math.round(Math.max(24 * root.ui, dialog.width * 0.04))
                        rightMargin: Math.round(Math.max(24 * root.ui, dialog.width * 0.04))
                    }
                    spacing: Math.round(24 * root.ui)
                    C.ActionButton {
                        id: reloadButton
                        text: qsTr("Reload and Clear Cookies")
                        pad: "L1"
                        key: "PgUp"
                        onClicked: reloadTimer.start()
                    }
                    C.ProgressBar {
                        id: browserProgresss
                        Layout.alignment: Qt.AlignVCenter
                        Layout.fillWidth: true
                        from: 0
                        to: 100
                        value: webView.web ? webView.web.loadProgress : 0
                        // Out of the way once the page is there.
                        opacity: value > 0 && value < 100 ? 1.0 : 0.0
                        focusPolicy: Qt.NoFocus

                        Behavior on opacity { NumberAnimation { duration: 200 } }
                    }
                    C.ActionButton {
                        id: extBrowserButton
                        pad: "R1"
                        key: "PgDn"
                        text: qsTr("Use My Own Browser")
                        onClicked: {
                            nativeTokenForm.visible = false;
                            psnTokenToolbar.visible = false;
                            nativeErrorGrid.visible = false;
                            webView.visible = false;
                            linkgrid.visible = true;
                            dialog.buttonVisible = true;
                            psnurl = Chiaki.openPsnLink();
                            if(psnurl)
                            {
                                openurl.selectAll();
                                openurl.copy();
                            }
                            pasteUrl.forceActiveFocus(Qt.TabFocusReason);
                        }
                    }
                }
            }
            Timer {
                id: reloadTimer
                interval: 0
                running: false
                onTriggered: {
                    Chiaki.clearCookies(webView.web.profile);
                    webView.web.profile.clearHttpCache();
                }
            }

            Timer {
                id: cacheClearTimer
                interval: 0
                running: false
                onTriggered: {
                    webView.web.profile.clearHttpCache();
                }
            }

            // What went wrong, and one button to try again.
            ColumnLayout {
                id: nativeErrorGrid
                visible: false
                anchors {
                    top: psnTokenToolbar.bottom
                    horizontalCenter: parent.horizontalCenter
                    topMargin: Math.round(40 * root.ui)
                }
                width: Math.min(parent.width - Math.round(48 * root.ui), Math.round(640 * root.ui))
                spacing: Math.round(12 * root.ui)

                Label {
                    id: nativeErrorHeader
                    Layout.fillWidth: true
                    text: qsTr("Could not get your PSN account ID")
                    font.bold: true
                    font.pixelSize: Math.round(20 * root.ui)
                    wrapMode: Text.WordWrap
                }

                Label {
                    id: nativeErrorLabel
                    Layout.fillWidth: true
                    color: theme.muted
                    wrapMode: Text.WordWrap
                }

                C.Button {
                    firstInFocusChain: true
                    lastInFocusChain: true
                    text: qsTr("Try Again")
                    onClicked: {
                        nativeErrorGrid.visible = false;
                        nativeErrorLabel.text = "";
                        nativeErrorLabel.visible = false;
                        webView.visible = true;
                        webView.web.url = Chiaki.psnLoginUrl();
                    }
                    Layout.alignment: Qt.AlignLeft
                    Layout.topMargin: Math.round(10 * root.ui)
                }
            }
            Item {
                id: webView
                property Item web: null
                anchors {
                    top: psnTokenToolbar.bottom
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                    leftMargin: Math.round(10 * root.ui)
                    rightMargin: Math.round(10 * root.ui)
                }
                property bool started: false
                Component.onCompleted: {
                    try {
                        web = Qt.createQmlObject("
                        import QtWebEngine
                        import QtQuick.Controls
                        import org.streetpea.chiaking
                        WebEngineView {
                            profile {
                                offTheRecord: false
                                storageName: 'psn-token'
                                onClearHttpCacheCompleted: {
                                    if(dialog.closing)
                                        root.closeDialog();
                                    else
                                        webView.web.reload();
                                }
                            }
                            settings {
                                // Load larger touch icons
                                touchIconsEnabled: true
                                localContentCanAccessRemoteUrls: true
                            }

                            onContextMenuRequested: (request) => request.accepted = true;
                            onNavigationRequested: (request) => {
                                if (Chiaki.checkPsnRedirectURL(request.url)) {
                                    logDialog.open()
                                    Chiaki.initPsnAuth(request.url, function(msg, ok, done) {
                                        if (!done)
                                            logArea.text += msg + '\n';
                                        else
                                        {
                                            logArea.text += msg + '\n';
                                            logDialog.finished = true;
                                        }
                                    });
                                    request.reject();
                                }
                                else
                                    request.accept();
                            }
                            onCertificateError: console.error(error.description);
                        }", webView, "webView");
                        Chiaki.setWebEngineHints(web.profile);
                        web.url = Chiaki.psnLoginUrl();
                        web.anchors.fill = webView;
                    } catch (error) {
                        console.error('Create webengine view failed with error:' + error);
                        extBrowserButton.clicked();
                    }
                }
            }
        }
        GridLayout {
            id: linkgrid
            visible: false
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Math.round(40 * root.ui)
            }
            columns: 2
            rowSpacing: Math.round(16 * root.ui)
            columnSpacing: Math.round(20 * root.ui)

            Label {
                text: qsTr("1. Open this address in your browser and sign in")
                visible: psnurl
            }

            TextField {
                id: openurl
                text: psnurl
                echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                visible: false
                Layout.preferredWidth: Math.round(400 * root.ui)
            }

            C.Button {
                id: copyUrl
                text: qsTr("Copy Address Again")
                onClicked: {
                    openurl.selectAll()
                    openurl.copy()
                }
                KeyNavigation.priority: KeyNavigation.BeforeItem
                KeyNavigation.up: copyUrl
                KeyNavigation.down: url
                visible: psnurl
            }

            Label {
                text: qsTr("2. Paste the address the browser ends on")
            }

            C.InputField {
                id: url
                echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                Layout.preferredWidth: Math.round(400 * root.ui)
                KeyNavigation.priority: {
                    if(readOnly)
                        KeyNavigation.BeforeItem
                    else
                        KeyNavigation.AfterItem
                }
                KeyNavigation.up: {
                    if(psnurl)
                        copyUrl
                    else
                        url
                }
                KeyNavigation.down: url
                KeyNavigation.right: pasteUrl
                C.Button {
                    id: pasteUrl
                    text: qsTr("Paste Address")
                    anchors {
                        left: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: Math.round(12 * root.ui)
                    }
                    onClicked: url.paste()
                    KeyNavigation.priority: KeyNavigation.BeforeItem
                    KeyNavigation.left: url
                    KeyNavigation.up: {
                        if(psnurl)
                            copyUrl
                        else
                            pasteUrl
                    }
                    KeyNavigation.down: pasteUrl
                }
            }
        }

        Item {
            C.PopupPanel {
                id: logDialog
                // Set once the sign-in has run its course, well or badly.
                property bool finished: false
                title: qsTr("Signing in to PSN")
                closeText: finished ? qsTr("Close") : qsTr("Cancel")
                closeKey: finished ? "Enter" : "Esc"
                closeGlyph: finished ? "cross" : "moon"
                closePolicy: Popup.NoAutoClose
                onOpened: logArea.forceActiveFocus(Qt.TabFocusReason)
                onClosed: root.showMainView();

                Flickable {
                    id: logFlick
                    implicitWidth: Math.round(600 * root.ui)
                    implicitHeight: Math.round(360 * root.ui)
                    clip: true
                    contentWidth: logArea.contentWidth
                    contentHeight: logArea.contentHeight
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        id: logScrollbar
                        policy: ScrollBar.AlwaysOn
                        visible: logFlick.contentHeight > logFlick.implicitHeight
                    }

                    Label {
                        id: logArea
                        width: logFlick.width
                        wrapMode: TextEdit.Wrap
                        Keys.onReturnPressed: if (logDialog.finished) logDialog.close()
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
    }
}