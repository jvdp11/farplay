import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

// The input that triggers an action: the controller's glyph while one is
// connected, the keyboard key otherwise.
Item {
    id: hint
    property string glyph: ""    // an element of the controller sheet: cross, moon, box, pyramid
    property string padIcon: ""  // or a standalone icon, such as qrc:/icons/l1.svg
    property string key: ""
    property color color: theme.muted
    readonly property bool pad: Chiaki.controllers.length > 0
    readonly property string padSource: glyph ? root.controllerButton(glyph) : padIcon

    visible: pad ? padSource !== "" : key !== ""
    implicitHeight: 22
    implicitWidth: pad ? 22 : Math.max(22, keyLabel.implicitWidth + 12)

    Image {
        anchors.fill: parent
        visible: hint.pad
        sourceSize: Qt.size(width, height)
        source: hint.pad ? hint.padSource : ""
    }

    Rectangle {
        anchors.fill: parent
        visible: !hint.pad
        color: "transparent"
        border.color: Qt.alpha(hint.color, 0.5)
        radius: Math.min(4, theme.radius)

        Label {
            id: keyLabel
            anchors.centerIn: parent
            text: hint.key
            color: hint.color
            font.pixelSize: 11
            font.bold: true
        }
    }
}
