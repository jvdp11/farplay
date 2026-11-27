import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

import "controls" as C

// The first start: sign in, find a console, register it. Each step shows
// whether it is done, and none of them is required to go on.
DialogView {
    id: welcome
    title: qsTr("Welcome to Farplay")
    description: qsTr("Three steps and you are playing. You can skip any of them and come back later from the main screen and the settings.")
    buttonText: registeredCount > 0 ? qsTr("Start Playing") : qsTr("Skip for Now")
    onAccepted: finish()
    onRejected: finish()

    readonly property bool signedIn: Chiaki.settings.psnAuthToken !== "" && Chiaki.settings.psnAccountId !== ""
    readonly property int registeredCount: Chiaki.settings.registeredHosts.length
    readonly property var found: {
        let list = [];
        const hosts = Chiaki.hosts;
        for (let i = 0; i < hosts.length; ++i)
            if (hosts[i].discovered && hosts[i].display)
                list.push({ index: i, host: hosts[i] });
        return list;
    }

    function finish() {
        // Asked once; the main screen and the settings offer all of it afterwards.
        Chiaki.settings.remotePlayAsk = false;
        Chiaki.settings.addSteamShortcutAsk = false;
    }

    component StepCard: Rectangle {
        id: card
        property int number: 1
        property bool done: false
        property string heading: ""
        property string note: ""
        default property alias content: body.data

        Layout.fillWidth: true
        implicitHeight: body.implicitHeight + Math.round(40 * root.ui)
        radius: root.corner
        color: Qt.alpha(theme.surface, 0.7)
        border.color: done ? Qt.alpha(theme.colors.green, 0.7) : theme.border

        RowLayout {
            anchors {
                fill: parent
                margins: Math.round(20 * root.ui)
            }
            spacing: Math.round(18 * root.ui)

            Rectangle {
                Layout.alignment: Qt.AlignTop
                implicitWidth: Math.round(34 * root.ui)
                implicitHeight: implicitWidth
                radius: width / 2
                color: card.done ? theme.colors.green : "transparent"
                border.width: card.done ? 0 : Math.max(1, Math.round(1.5 * root.ui))
                border.color: theme.foreground

                Label {
                    anchors.centerIn: parent
                    text: card.done ? "✓" : card.number
                    color: card.done ? theme.background : theme.foreground
                    font.pixelSize: Math.round(16 * root.ui)
                    font.bold: true
                }
            }

            ColumnLayout {
                id: body
                Layout.fillWidth: true
                spacing: Math.round(10 * root.ui)

                Label {
                    text: card.heading
                    font.pixelSize: Math.round(20 * root.ui)
                    font.bold: true
                }

                Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: card.note
                    color: theme.muted
                    font.pixelSize: Math.round(15 * root.ui)
                    wrapMode: Text.WordWrap
                }
            }
        }
    }

    Item {
        ColumnLayout {
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Math.round(16 * root.ui)
            }
            width: Math.min(parent.width - Math.round(96 * root.ui), Math.round(860 * root.ui))
            spacing: Math.round(14 * root.ui)

            StepCard {
                number: 1
                done: welcome.signedIn
                heading: welcome.signedIn
                    ? qsTr("Signed in as %1").arg(Chiaki.settings.psnOnlineId || qsTr("your PSN account"))
                    : qsTr("Sign in to PlayStation Network")
                note: welcome.signedIn
                    ? qsTr("Your consoles register without a code, and you can play away from home.")
                    : qsTr("Optional. With it your consoles register without a code and you can play away from home. You sign in on PlayStation's own page.")

                C.Button {
                    visible: !welcome.signedIn
                    firstInFocusChain: true
                    text: qsTr("Sign In")
                    help: qsTr("Opens PlayStation's sign-in page. Farplay keeps only the token it hands back.")
                    onClicked: root.showPSNTokenDialog(false)
                }
            }

            StepCard {
                number: 2
                done: welcome.registeredCount > 0
                heading: welcome.registeredCount > 0 ? qsTr("Console registered") : qsTr("Register your console")
                note: welcome.found.length > 0
                    ? (welcome.signedIn
                        ? qsTr("Choose your console. Signed in, it registers by itself after you confirm.")
                        : qsTr("Choose your console, then enter the 8-digit code it shows under Settings › System › Remote Play › Link Device."))
                    : qsTr("Looking for consoles on this network… Turn yours on, and enable Remote Play on it under Settings › System › Remote Play.")

                Repeater {
                    model: welcome.found

                    RowLayout {
                        id: foundRow
                        required property var modelData
                        spacing: Math.round(14 * root.ui)

                        C.Button {
                            text: foundRow.modelData.host.registered ? qsTr("Registered") : qsTr("Register")
                            enabled: !foundRow.modelData.host.registered
                            help: qsTr("Pairs Farplay with this console. It only needs doing once.")
                            onClicked: Chiaki.connectToHost(foundRow.modelData.index, foundRow.modelData.host.name)
                        }

                        Label {
                            text: foundRow.modelData.host.name || foundRow.modelData.host.address
                            font.pixelSize: Math.round(17 * root.ui)
                            font.bold: true
                        }

                        Label {
                            text: (foundRow.modelData.host.ps5 ? "PlayStation 5" : "PlayStation 4") + "  ·  " + (foundRow.modelData.host.state === "standby" ? qsTr("in rest mode") : qsTr("on"))
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }
                    }
                }

                C.Button {
                    text: qsTr("Add a Console by Address")
                    lastInFocusChain: true
                    help: qsTr("For a console on another network or behind a VPN, which doesn't show up by itself.")
                    onClicked: root.showManualHostDialog()
                }
            }

            StepCard {
                number: 3
                done: false
                heading: qsTr("Play")
                note: qsTr("On the main screen, choose your console and connect. A DualSense by USB cable gives the full experience; the keyboard works too.")
            }
        }
    }
}
