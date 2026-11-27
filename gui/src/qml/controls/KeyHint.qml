import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

// The input that triggers an action, as a small chip in the theme's colors:
// the controller's button while one is connected, the keyboard key otherwise.
Item {
    id: hint
    property string glyph: ""  // a face button: cross, moon, box, pyramid
    property string pad: ""    // or any other controller button, by its label: L1, R3
    property string key: ""
    property color color: theme.muted
    // Callers hide the hint with this; visible also depends on there being one to show.
    property bool shown: true
    readonly property bool usePad: Chiaki.controllers.length > 0 || lookView.startsWith("pad")
    readonly property bool playStation: {
        for (let i = 0; i < Chiaki.controllers.length; ++i)
            if (Chiaki.controllers[i].playStation)
                return true;
        return false;
    }
    // PlayStation pads show their shapes, every other pad its letters. The
    // shapes and the menu button are drawn, since fonts render them unevenly.
    readonly property string shape: !usePad ? ""
                                  : glyph && playStation ? glyph
                                  : !glyph && pad === "menu" ? "menu"
                                  : ""
    readonly property string label: shape ? ""
                                  : !usePad ? key
                                  : glyph ? ({ cross: "A", moon: "B", box: "X", pyramid: "Y" })[glyph]
                                  : pad
    readonly property bool face: usePad && glyph !== ""

    visible: shown && (label !== "" || shape !== "")
    implicitHeight: Math.round(24 * root.ui)
    implicitWidth: Math.max(implicitHeight, keyLabel.implicitWidth + Math.round(12 * root.ui))

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: Qt.alpha(hint.color, 0.5)
        // Face buttons are round, like the buttons themselves.
        radius: hint.face ? height / 2 : Math.round(5 * root.ui)

        Label {
            id: keyLabel
            anchors.centerIn: parent
            text: hint.label
            color: hint.color
            font.pixelSize: Math.round(12 * root.ui)
            font.bold: true
        }

        Canvas {
            id: shapeCanvas
            anchors.centerIn: parent
            width: 12
            height: 12
            scale: root.ui * 1.1
            visible: hint.shape !== ""
            property color stroke: hint.color
            property string shape: hint.shape
            onStrokeChanged: requestPaint()
            onShapeChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.strokeStyle = stroke;
                ctx.lineWidth = 1.6;
                ctx.lineCap = "round";
                ctx.lineJoin = "round";
                ctx.beginPath();
                switch (shape) {
                case "cross":
                    ctx.moveTo(2, 2); ctx.lineTo(10, 10);
                    ctx.moveTo(10, 2); ctx.lineTo(2, 10);
                    break;
                case "moon":
                    ctx.arc(6, 6, 4.4, 0, 2 * Math.PI);
                    break;
                case "box":
                    ctx.rect(2, 2, 8, 8);
                    break;
                case "pyramid":
                    ctx.moveTo(6, 1.5); ctx.lineTo(10.8, 10); ctx.lineTo(1.2, 10); ctx.closePath();
                    break;
                case "menu":
                    ctx.moveTo(2, 3); ctx.lineTo(10, 3);
                    ctx.moveTo(2, 6); ctx.lineTo(10, 6);
                    ctx.moveTo(2, 9); ctx.lineTo(10, 9);
                    break;
                }
                ctx.stroke();
            }
        }
    }
}
