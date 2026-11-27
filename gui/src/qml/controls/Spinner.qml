import QtQuick

// Something is happening: a ring of dots chasing its bright head around.
// One rotation drives it, and it stops whenever it isn't shown.
Item {
    id: spinner
    property bool running: true
    property color color: theme.foreground
    property color headColor: theme.accent
    readonly property int dots: 10

    implicitWidth: Math.round(64 * root.ui)
    implicitHeight: implicitWidth

    Item {
        id: wheel
        anchors.fill: parent

        Repeater {
            model: spinner.dots

            Rectangle {
                required property int index
                // 0 is the head; the tail thins and fades behind it.
                readonly property real fade: 1 - index / spinner.dots
                readonly property real angle: -index * 2 * Math.PI / spinner.dots
                readonly property real orbit: wheel.width * 0.39
                width: Math.max(2, wheel.width * (0.07 + 0.11 * fade * fade))
                height: width
                radius: width / 2
                x: wheel.width / 2 + orbit * Math.sin(angle) - width / 2
                y: wheel.height / 2 - orbit * Math.cos(angle) - height / 2
                color: index === 0 ? spinner.headColor : spinner.color
                opacity: index === 0 ? 1.0 : 0.08 + 0.72 * fade * fade
                antialiasing: true
            }
        }

        NumberAnimation on rotation {
            running: spinner.running && spinner.visible
            loops: Animation.Infinite
            from: 0
            to: 360
            duration: 1100
        }
    }
}
