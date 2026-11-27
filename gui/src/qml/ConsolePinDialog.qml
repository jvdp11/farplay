import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

import "controls" as C

DialogView {
    property var consoleIndex
    title: qsTr("Console Login PIN")
    description: qsTr("If your account on the console asks for a 4-digit PIN at sign-in, save it here and Farplay enters it for you when connecting. Leave it empty to be asked each time.")
    buttonText: qsTr("Save")
    buttonEnabled: pin.acceptableInput
    onAccepted: {
        Chiaki.setConsolePin(consoleIndex, pin.text.trim());
        stack.pop();
    }

    Item {
        GridLayout {
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Math.round(20 * root.ui)
            }
            columns: 2
            rowSpacing: Math.round(10 * root.ui)
            columnSpacing: Math.round(20 * root.ui)
            Label {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Login PIN (4 digits)")
            }

            C.InputField {
                id: pin
                validator: RegularExpressionValidator { regularExpression: /[0-9]{4}/ }
                echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                Layout.preferredWidth: Math.round(400 * root.ui)
            }
        }
    }
}