import QtQuick
import QtQuick.Effects

import org.streetpea.chiaking

import "controls" as C

// The menu over a running stream: who you are connected to and how the link
// is doing on top, and a row of pills under it. Left and right walk the row,
// up and down change a value, back closes.
FocusScope {
    id: menu
    property Item initialFocusItem: closeButton
    readonly property real u: root.ui
    readonly property bool zoomed: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom
    readonly property bool custom: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom

    signal closeRequested()
    signal endRequested()
    signal displaySettingsRequested()
    signal placeboSettingsRequested()

    function setPreset(preset) {
        Chiaki.window.videoPreset = preset;
        Chiaki.settings.videoPreset = preset;
    }
    // Scrolls the row so the pill in focus is in view.
    function reveal(item) {
        if (!item.activeFocus)
            return;
        const gap = Math.round(24 * u);
        const left = pills.x + item.x - gap;
        const right = pills.x + item.x + item.width + gap;
        let to = strip.contentX;
        if (left < to)
            to = Math.max(0, left);
        else if (right > to + strip.width)
            to = Math.min(Math.max(0, strip.contentWidth - strip.width), right - strip.width);
        if (to === strip.contentX)
            return;
        glide.to = to;
        glide.restart();
    }

    Keys.onEscapePressed: closeRequested()
    Keys.onMenuPressed: closeRequested()

    RectangularShadow {
        anchors.fill: panel
        radius: panel.radius
        offset.y: Math.round(6 * menu.u)
        blur: Math.round(24 * menu.u)
        color: Qt.alpha("black", 0.45)
    }

    Rectangle {
        id: panel
        anchors {
            fill: parent
            leftMargin: Math.round(20 * menu.u)
            rightMargin: Math.round(20 * menu.u)
            topMargin: Math.round(14 * menu.u)
            bottomMargin: Math.round(20 * menu.u)
        }
        radius: Math.round(root.corner * 1.5)
        color: Qt.alpha(theme.surface, 0.94)
        border.color: Qt.alpha(theme.foreground, 0.16)
    }

    // Who, and how well.
    Item {
        id: infoRow
        anchors {
            top: panel.top
            left: panel.left
            right: panel.right
            topMargin: Math.round(16 * menu.u)
            leftMargin: Math.round(26 * menu.u)
            rightMargin: Math.round(26 * menu.u)
        }
        height: Math.round(30 * menu.u)

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(10 * menu.u)

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(10 * menu.u)
                height: width
                radius: width / 2
                color: !Chiaki.session ? theme.muted : Chiaki.session.connected ? theme.colors.green : theme.colors.orange
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.StyledText
                color: theme.foreground
                font.pixelSize: Math.round(18 * menu.u)
                text: {
                    if (!Chiaki.session)
                        return qsTr("No session");
                    const host = Chiaki.settings.streamerMode ? qsTr("hidden") : Chiaki.session.host;
                    return (Chiaki.session.connected ? qsTr("Connected to <b>%1</b>") : qsTr("Connecting to <b>%1</b>")).arg(host);
                }
            }
        }

        Row {
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            spacing: Math.round(26 * menu.u)

            Repeater {
                model: [
                    {
                        value: Chiaki.session ? Chiaki.session.measuredBitrate.toFixed(1) : "–",
                        label: qsTr("Mbps"),
                        color: theme.accent,
                        shown: true
                    },
                    {
                        value: (((Chiaki.session && isFinite(Chiaki.session.averagePacketLoss)) ? Chiaki.session.averagePacketLoss : 0) * 100).toFixed(1) + "%",
                        label: qsTr("packet loss"),
                        color: Chiaki.session && Chiaki.session.averagePacketLoss > 0.001 ? theme.colors.red : theme.foreground,
                        shown: !!Chiaki.session
                    },
                    {
                        value: String(Chiaki.window.droppedFrames),
                        label: qsTr("dropped frames"),
                        color: theme.colors.red,
                        shown: Chiaki.window.droppedFrames > 0
                    },
                    // What the connection test measured before the stream started.
                    {
                        value: Chiaki.session && Chiaki.session.measuredRtt > 0 ? Chiaki.session.measuredRtt.toFixed(Chiaki.session.measuredRtt < 10 ? 1 : 0) : "–",
                        label: qsTr("ms to console"),
                        color: Chiaki.session && Chiaki.session.networkPathSuspicious ? theme.colors.orange : theme.foreground,
                        shown: !!Chiaki.session && Chiaki.session.measuredRtt > 0
                    },
                    {
                        value: Chiaki.session ? Chiaki.session.streamHeight + "p" : "–",
                        label: Chiaki.session && Chiaki.session.autoQualityLowered ? qsTr("lowered for this connection") : qsTr("stream"),
                        color: Chiaki.session && Chiaki.session.autoQualityLowered ? theme.colors.orange : theme.foreground,
                        shown: !!Chiaki.session && Chiaki.session.streamHeight > 0
                    },
                    {
                        value: qsTr("Slow route"),
                        label: qsTr("check for a VPN carrying local traffic"),
                        color: theme.colors.orange,
                        shown: !!Chiaki.session && Chiaki.session.networkPathSuspicious
                    }
                ]

                Row {
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    visible: modelData.shown
                    spacing: Math.round(7 * menu.u)

                    Text {
                        id: statValue
                        text: modelData.value
                        color: modelData.color
                        font.pixelSize: Math.round(20 * menu.u)
                        font.bold: true
                    }

                    Text {
                        anchors.baseline: statValue.baseline
                        text: modelData.label
                        color: theme.muted
                        font.pixelSize: Math.round(14 * menu.u)
                    }
                }
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(8 * menu.u)

                C.KeyHint {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "moon"
                    key: "Esc"
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: qsTr("Close")
                    color: theme.muted
                    font.pixelSize: Math.round(14 * menu.u)
                }
            }
        }
    }

    Flickable {
        id: strip
        anchors {
            left: panel.left
            right: panel.right
            bottom: panel.bottom
            leftMargin: Math.round(8 * menu.u)
            rightMargin: Math.round(8 * menu.u)
            bottomMargin: Math.round(10 * menu.u)
        }
        height: Math.round(64 * menu.u)
        clip: true
        contentWidth: pills.width + Math.round(36 * menu.u)
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentWidth > width

        NumberAnimation {
            id: glide
            target: strip
            property: "contentX"
            duration: 200
            easing.type: Easing.OutCubic
        }

        Row {
            id: pills
            x: Math.round(18 * menu.u)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(10 * menu.u)

            component Divider: Item {
                width: Math.round(13 * menu.u)
                height: Math.round(44 * menu.u)

                Rectangle {
                    anchors.centerIn: parent
                    width: 1
                    height: Math.round(22 * menu.u)
                    color: Qt.alpha(theme.foreground, 0.2)
                }
            }

            C.MenuChip {
                id: closeButton
                text: qsTr("End Session")
                onActivated: menu.endRequested()
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.right: volumeDial
            }

            Divider {}

            C.MenuDial {
                id: volumeDial
                text: qsTr("Volume")
                from: 0
                to: 128
                keyStep: 4
                value: Chiaki.settings.audioVolume
                valueText: ((value / 128.0) * 100).toFixed(0) + "%"
                onMoved: value => Chiaki.settings.audioVolume = Math.round(value)
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: closeButton
                KeyNavigation.right: muteButton
            }

            C.MenuChip {
                id: muteButton
                text: qsTr("Microphone")
                toggle: true
                enabled: Chiaki.session && Chiaki.session.connected
                on: Chiaki.session && !Chiaki.session.muted
                onActivated: Chiaki.session.muted = !Chiaki.session.muted
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: volumeDial
                KeyNavigation.right: zoomButton
            }

            Divider {}

            C.MenuChip {
                id: zoomButton
                text: qsTr("Zoom")
                toggle: true
                on: menu.zoomed
                onActivated: Chiaki.window.videoMode = menu.zoomed ? ChiakiWindow.VideoMode.Normal : ChiakiWindow.VideoMode.Zoom
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: muteButton
                KeyNavigation.right: menu.zoomed ? zoomFactor : stretchButton
            }

            C.MenuDial {
                id: zoomFactor
                visible: menu.zoomed
                text: qsTr("Factor")
                from: -1
                to: 4
                keyStep: 0.05
                value: Chiaki.window.ZoomFactor
                valueText: value <= -1 ? qsTr("No Black Bars")
                         : value >= 0 ? qsTr("%1 x").arg((value + 1).toFixed(2))
                         : qsTr("%1 x").arg(value.toFixed(2))
                onMoved: value => {
                    const rounded = Math.round(value * 100) / 100;
                    Chiaki.window.ZoomFactor = rounded;
                    Chiaki.settings.sZoomFactor = rounded;
                }
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: zoomButton
                KeyNavigation.right: stretchButton
            }

            C.MenuChip {
                id: stretchButton
                text: qsTr("Stretch")
                toggle: true
                on: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Stretch
                onActivated: Chiaki.window.videoMode = on ? ChiakiWindow.VideoMode.Normal : ChiakiWindow.VideoMode.Stretch
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: menu.zoomed ? zoomFactor : zoomButton
                KeyNavigation.right: defaultButton
            }

            Divider {}

            C.MenuChip {
                id: defaultButton
                text: qsTr("Default")
                toggle: true
                on: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Default
                onActivated: menu.setPreset(ChiakiWindow.VideoPreset.Default)
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: stretchButton
                KeyNavigation.right: highQualityButton
            }

            C.MenuChip {
                id: highQualityButton
                text: qsTr("High Quality")
                toggle: true
                on: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.HighQuality
                onActivated: menu.setPreset(ChiakiWindow.VideoPreset.HighQuality)
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: defaultButton
                KeyNavigation.right: highQualitySpatialButton
            }

            C.MenuChip {
                id: highQualitySpatialButton
                text: qsTr("HQ + Spatial")
                toggle: true
                on: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.HighQualitySpatial
                onActivated: menu.setPreset(ChiakiWindow.VideoPreset.HighQualitySpatial)
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: highQualityButton
                KeyNavigation.right: highQualityAdvancedSpatialButton
            }

            C.MenuChip {
                id: highQualityAdvancedSpatialButton
                text: qsTr("HQ + Advanced Spatial")
                toggle: true
                on: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial
                onActivated: menu.setPreset(ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial)
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: highQualitySpatialButton
                KeyNavigation.right: customButton
            }

            C.MenuChip {
                id: customButton
                text: qsTr("Custom")
                toggle: true
                on: menu.custom
                onActivated: menu.setPreset(ChiakiWindow.VideoPreset.Custom)
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: highQualityAdvancedSpatialButton
                KeyNavigation.right: displaySettingsButton
            }

            Divider {}

            C.MenuChip {
                id: displaySettingsButton
                text: qsTr("Display…")
                onActivated: menu.displaySettingsRequested()
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: customButton
                KeyNavigation.right: menu.custom ? placeboSettingsButton : displaySettingsButton
            }

            C.MenuChip {
                id: placeboSettingsButton
                visible: menu.custom
                text: qsTr("Renderer…")
                onActivated: menu.placeboSettingsRequested()
                onActiveFocusChanged: menu.reveal(this)
                KeyNavigation.left: displaySettingsButton
            }
        }
    }

    // More pills wait past an edge: the row fades out there.
    Repeater {
        model: 2

        Rectangle {
            required property int index
            readonly property bool atEnd: index === 1
            visible: atEnd ? strip.contentX < strip.contentWidth - strip.width - 1 : strip.contentX > 1
            anchors {
                top: strip.top
                bottom: strip.bottom
                left: atEnd ? undefined : strip.left
                right: atEnd ? strip.right : undefined
            }
            width: Math.round(40 * menu.u)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: atEnd ? 0.0 : 1.0; color: Qt.alpha(theme.surface, 0.0) }
                GradientStop { position: atEnd ? 1.0 : 0.0; color: theme.surface }
            }
        }
    }
}
