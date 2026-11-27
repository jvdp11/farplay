import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import "controls" as C

import org.streetpea.chiaking

Rectangle {
    id: view
    property bool allowClose: false
    property bool textVisible: false
    color: "transparent"

    function stop() {
        if (!allowClose)
            return;
        Chiaki.stopAutoConnect();
        root.showMainView();
    }

    function cancel() {
        if(!allowClose)
            return;
        view.textVisible = false;
        infoLabel.text = qsTr("Cancelling…");
        failTimer.start();
    }

    Keys.onEscapePressed: view.cancel()

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: view.cancel()
    }

    MouseArea {
        anchors.fill: parent
        enabled: view.allowClose
        acceptedButtons: Qt.RightButton
        onClicked: view.cancel()
    }

    Label {
        id: infoLabel
        anchors.centerIn: parent
        opacity: view.allowClose ? 1.0 : 0.0
        visible: opacity
        text: qsTr("Waking the console…")

        Behavior on opacity { NumberAnimation { duration: 250 } }
    }

    Item {
        anchors {
            top: parent.verticalCenter
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }

        BusyIndicator {
            id: spinner
            anchors.centerIn: parent
            width: 70
            height: width
            running: view.visible
        }
        Row {
            id: closeMessageLabel
            anchors {
                top: spinner.bottom
                horizontalCenter: spinner.horizontalCenter
                topMargin: 30
            }
            spacing: Math.round(10 * root.ui)
            opacity: textVisible ? 1.0: 0.0
            visible: opacity

            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Press")
            }
            C.KeyHint {
                anchors.verticalCenter: parent.verticalCenter
                glyph: "moon"
                key: "Esc"
                color: theme.foreground
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("to cancel")
            }
        }
    }

    Timer {
        interval: 1500
        running: true
        onTriggered: {
            view.allowClose = true
            view.textVisible = true
        }
    }

    Timer {
        id: failTimer
        interval: 2000
        running: false
        onTriggered: view.stop();
    }

    Connections {
        target: Chiaki

        function onWakeupStartFailed() {
            view.textVisible = false;
            infoLabel.text = qsTr("The console didn't answer in time.");
            failTimer.start();
        }
    }
}
