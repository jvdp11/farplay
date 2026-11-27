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
            running: view.visible
        }

        Label {
            id: infoLabel
            anchors {
                top: spinner.bottom
                horizontalCenter: spinner.horizontalCenter
                topMargin: Math.round(36 * root.ui)
            }
            opacity: view.allowClose ? 1.0 : 0.0
            text: qsTr("Waking the console…")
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
            opacity: textVisible ? 1.0: 0.0
            visible: opacity

            Behavior on opacity { NumberAnimation { duration: 250 } }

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
                text: qsTr("to cancel")
                color: theme.muted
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
