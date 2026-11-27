import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

// A small dialog over a dimmed page: a title, what the caller puts in it, and
// a pill to close it. Which keys close it is left to the caller, since some
// of these wait for a key or a controller button of their own.
Dialog {
    id: panel
    default property alias body: bodyColumn.data
    property string closeText: qsTr("Close")
    // The key and controller button drawn on the pill, when the caller handles them.
    property string closeKey: ""
    property string closeGlyph: ""

    parent: Overlay.overlay
    // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.surface
    Material.foreground: theme.foreground
    x: Math.round((root.width - width) / 2)
    y: Math.round((root.height - height) / 2)
    modal: true
    padding: Math.round(30 * root.ui)
    font.pixelSize: Math.round(17 * root.ui)
    header: null

    background: Rectangle {
        radius: Math.round(root.corner * 1.5)
        color: theme.surface
        border.color: theme.border
    }
    // The overlay has no size of its own here, so the dim takes the root's.
    Overlay.modal: Item {
        Rectangle {
            width: root.width
            height: root.height
            color: Qt.alpha("black", theme.light ? 0.3 : 0.5)
        }

        Behavior on opacity { NumberAnimation { duration: 160 } }
    }
    enter: Transition {
        ParallelAnimation {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 160; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1.0; duration: 220; easing.type: Easing.OutBack }
        }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120 }
    }

    contentItem: ColumnLayout {
        spacing: Math.round(18 * root.ui)

        Label {
            Layout.fillWidth: true
            visible: text !== ""
            text: panel.title
            font.bold: true
            font.pixelSize: Math.round(22 * root.ui)
            horizontalAlignment: Text.AlignHCenter
        }

        ColumnLayout {
            id: bodyColumn
            spacing: Math.round(12 * root.ui)
        }

        ActionButton {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(4 * root.ui)
            text: panel.closeText
            key: panel.closeKey
            glyph: panel.closeGlyph
            onClicked: panel.close()
        }
    }
}
