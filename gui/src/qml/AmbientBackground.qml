import QtQuick

// A slow, living backdrop behind the menus: glows and ribbons of light in the
// theme's colors, drawn by a shader so the gradients stay smooth, with a few
// motes rising through them. It stops entirely while it isn't shown.
Item {
    id: bg
    // It rests while hidden and while another app is in use, so an open home screen costs nothing.
    property bool running: visible && Qt.application.state === Qt.ApplicationActive

    ShaderEffect {
        anchors.fill: parent
        fragmentShader: "qrc:/shaders/ambient.frag.qsb"

        property real time: 0
        readonly property real aspect: width / Math.max(1, height)
        // Light added to a light background washes out, so it gets less.
        readonly property real strength: theme.light ? 0.25 : 1.0
        readonly property real vignette: theme.light ? 0.4 : 1.0
        readonly property color base: theme.background
        readonly property color deep: Qt.darker(theme.background, theme.light ? 1.06 : 1.6)
        // The tints are dimmed here so the shader can simply add them.
        readonly property color tintA: Qt.rgba(theme.accent.r * 0.42, theme.accent.g * 0.42, theme.accent.b * 0.42, 1)
        readonly property color tintB: Qt.rgba(theme.colors.blue.r * 0.40, theme.colors.blue.g * 0.40, theme.colors.blue.b * 0.40, 1)
        readonly property color tintC: Qt.rgba(theme.colors.magenta.r * 0.36, theme.colors.magenta.g * 0.36, theme.colors.magenta.b * 0.36, 1)

        // An hour of seconds, then around again; the motion has no seam worth seeing.
        NumberAnimation on time {
            running: bg.running
            loops: Animation.Infinite
            from: 0
            to: 3600
            duration: 3600000
        }
    }

    // Motes: each rises a little and fades, on its own clock.
    Repeater {
        model: 48

        Rectangle {
            id: mote
            required property int index
            // Spread without a random source, so every start looks the same.
            readonly property real u: (index * 0.61803398875) % 1
            readonly property real v: (index * 0.41421356237) % 1
            readonly property real rise: 60 + 140 * u
            width: Math.round((1.5 + 2.5 * v) * root.ui)
            height: width
            radius: width / 2
            color: theme.foreground
            antialiasing: true
            x: bg.width * u
            y: bg.height * (0.15 + 0.85 * v)
            opacity: 0

            ParallelAnimation {
                running: bg.running
                loops: Animation.Infinite
                SequentialAnimation {
                    PauseAnimation { duration: 9000 * mote.v }
                    NumberAnimation { target: mote; property: "opacity"; to: 0.10 + 0.25 * mote.u; duration: 3000; easing.type: Easing.InOutSine }
                    PauseAnimation { duration: 4000 + 5000 * mote.u }
                    NumberAnimation { target: mote; property: "opacity"; to: 0; duration: 3000; easing.type: Easing.InOutSine }
                }
                SequentialAnimation {
                    PauseAnimation { duration: 9000 * mote.v }
                    NumberAnimation { target: mote; property: "y"; from: bg.height * (0.15 + 0.85 * mote.v); to: bg.height * (0.15 + 0.85 * mote.v) - mote.rise; duration: 10000 + 5000 * mote.u }
                }
            }
        }
    }
}
