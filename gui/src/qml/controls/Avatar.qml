import QtQuick
import QtQuick.Effects

// A round profile picture with a thin ring, or an initial when there is none.
Item {
    id: avatar
    property string source: ""
    property string name: ""
    readonly property bool pictured: picture.status === Image.Ready

    implicitWidth: Math.round(36 * root.ui)
    implicitHeight: implicitWidth

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Qt.alpha(theme.foreground, 0.14)
        visible: !avatar.pictured

        Text {
            anchors.centerIn: parent
            text: avatar.name ? avatar.name.charAt(0).toUpperCase() : "?"
            color: theme.foreground
            font.pixelSize: Math.round(avatar.height * 0.45)
            font.bold: true
        }
    }

    Image {
        id: picture
        anchors.fill: parent
        source: avatar.source
        sourceSize: Qt.size(width * 2, height * 2)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
        layer.enabled: true
    }

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: width / 2
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: parent
        source: picture
        maskEnabled: true
        maskSource: mask
        visible: avatar.pictured
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: Math.max(1, Math.round(1.5 * root.ui))
        border.color: Qt.alpha(theme.foreground, 0.55)
    }
}
