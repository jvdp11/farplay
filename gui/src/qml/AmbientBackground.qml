import QtQuick
import QtQuick.Shapes

// A slow, living backdrop behind the menus: soft glows in the theme's colors
// drifting over the background, and a few motes rising through them. It only
// moves transforms and opacity, and stops entirely while it isn't shown.
Item {
    id: bg
    property bool running: visible
    readonly property real strength: theme.light ? 0.16 : 0.30

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: theme.background }
            GradientStop { position: 1.0; color: Qt.darker(theme.background, theme.light ? 1.05 : 1.45) }
        }
    }

    component Glow: Shape {
        id: glow
        property color tint
        property real size: 600
        property real fromX
        property real toX
        property real fromY
        property real toY
        property int period: 24000
        width: size
        height: size
        x: fromX
        y: fromY

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: glow.size / 2
                centerY: glow.size / 2
                focalX: centerX
                focalY: centerY
                centerRadius: glow.size / 2
                GradientStop { position: 0.0; color: Qt.alpha(glow.tint, bg.strength) }
                GradientStop { position: 0.55; color: Qt.alpha(glow.tint, bg.strength * 0.35) }
                GradientStop { position: 1.0; color: Qt.alpha(glow.tint, 0) }
            }
            PathAngleArc {
                centerX: glow.size / 2
                centerY: glow.size / 2
                radiusX: glow.size / 2
                radiusY: glow.size / 2
                startAngle: 0
                sweepAngle: 360
            }
        }

        SequentialAnimation on x {
            running: bg.running
            loops: Animation.Infinite
            NumberAnimation { to: glow.toX; duration: glow.period; easing.type: Easing.InOutSine }
            NumberAnimation { to: glow.fromX; duration: glow.period; easing.type: Easing.InOutSine }
        }
        SequentialAnimation on y {
            running: bg.running
            loops: Animation.Infinite
            NumberAnimation { to: glow.toY; duration: glow.period * 1.3; easing.type: Easing.InOutSine }
            NumberAnimation { to: glow.fromY; duration: glow.period * 1.3; easing.type: Easing.InOutSine }
        }
    }

    Glow {
        tint: theme.accent
        size: bg.width * 0.75
        fromX: -size * 0.35; toX: bg.width * 0.15
        fromY: -size * 0.45; toY: -size * 0.15
        period: 26000
    }
    Glow {
        tint: theme.colors.blue
        size: bg.width * 0.65
        fromX: bg.width * 0.55; toX: bg.width * 0.25
        fromY: bg.height * 0.35; toY: bg.height * 0.6
        period: 31000
    }
    Glow {
        tint: theme.colors.magenta
        size: bg.width * 0.5
        fromX: bg.width * 0.7; toX: bg.width * 0.5
        fromY: -size * 0.3; toY: bg.height * 0.1
        period: 22000
    }

    // Motes: each rises a little and fades, on its own clock.
    Repeater {
        model: 36

        Rectangle {
            id: mote
            required property int index
            // Spread without a random source, so every start looks the same.
            readonly property real u: (index * 0.61803398875) % 1
            readonly property real v: (index * 0.41421356237) % 1
            readonly property real rise: 60 + 140 * u
            width: 2 + 3 * v
            height: width
            radius: width / 2
            color: theme.foreground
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
