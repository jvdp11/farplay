import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "controls" as C

// What connecting to a console consists of, ticked off as it happens.
// `stage` follows the session: 0 nothing yet, 1 reaching the console,
// 2 signing in, 3 testing the connection, 4 starting the stream.
ColumnLayout {
    id: steps
    property int stage: 0
    // The console has to be woken first.
    property bool waking: false
    // The session only exists to send the console to rest.
    property bool restOnly: false
    // The stream is up and the first picture is being waited for.
    property bool streaming: false
    property color ink: theme.foreground

    readonly property var entries: {
        let list = [];
        if (waking)
            list.push({ at: 0, text: qsTr("Waking the console") });
        list.push({ at: 1, text: qsTr("Reaching the console") });
        list.push({ at: 2, text: qsTr("Signing in") });
        list.push({ at: 3, text: qsTr("Testing the connection") });
        list.push({ at: 4, text: restOnly ? qsTr("Sending it to rest mode") : qsTr("Starting the stream") });
        return list;
    }

    spacing: Math.round(14 * root.ui)

    Repeater {
        model: steps.entries

        RowLayout {
            id: row
            required property var modelData
            readonly property bool done: steps.stage > modelData.at
            readonly property bool active: steps.stage === modelData.at
            spacing: Math.round(16 * root.ui)
            opacity: done || active ? 1.0 : 0.4

            Behavior on opacity { NumberAnimation { duration: 200 } }

            Item {
                implicitWidth: Math.round(26 * root.ui)
                implicitHeight: implicitWidth

                C.Spinner {
                    anchors.fill: parent
                    color: steps.ink
                    visible: row.active
                    running: row.active && steps.visible
                }

                // Done: a ring with a tick. Still to come: an empty ring.
                Rectangle {
                    anchors.fill: parent
                    visible: !row.active
                    radius: width / 2
                    color: row.done ? steps.ink : "transparent"
                    border.width: row.done ? 0 : Math.max(1, Math.round(1.5 * root.ui))
                    border.color: steps.ink

                    Canvas {
                        anchors.fill: parent
                        visible: row.done
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.strokeStyle = Qt.colorEqual(steps.ink, "white") ? "black" : theme.background;
                            ctx.lineWidth = Math.max(2, width * 0.11);
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";
                            ctx.beginPath();
                            ctx.moveTo(width * 0.28, height * 0.52);
                            ctx.lineTo(width * 0.44, height * 0.68);
                            ctx.lineTo(width * 0.73, height * 0.35);
                            ctx.stroke();
                        }
                    }
                }
            }

            Label {
                text: row.modelData.text
                color: steps.ink
                font.pixelSize: Math.round(19 * root.ui)
                font.bold: row.active
            }
        }
    }
}
