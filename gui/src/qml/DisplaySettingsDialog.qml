import QtCore
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs

import org.streetpea.chiaking

import "controls" as C

DialogView {
    id: dialog
    property alias gridHeight: displayGrid.height
    title: qsTr("Display Settings")
    buttonVisible: false

    Item {
        // Stream Display Settings
        GridLayout {
            id: displayGrid
            // One width for every control, given up evenly when the panel is narrow.
            readonly property int controlWidth: Math.round(520 * root.ui)
            // Room at a slider's right for the value written beside it.
            readonly property int valueRoom: Math.round(110 * root.ui)
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: Math.round(20 * root.ui)
            }
            width: Math.min(implicitWidth, parent.width - Math.round(64 * root.ui))
            columns: 3
            rowSpacing: Math.round(10 * root.ui)
            columnSpacing: Math.round(20 * root.ui)

            Label {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Target Primaries")
            }

            C.ComboBox {
                firstInFocusChain: true
                Layout.fillWidth: true
                Layout.preferredWidth: displayGrid.controlWidth
                model: [qsTr("Auto"), qsTr("ITU-R Rec. BT.601 NTSC (Standard Gamut)"), qsTr("ITU-R Rec. BT.601 PAL (Standard Gamut)"), qsTr("ITU-R Rec. BT.709 (Standard Gamut)"), qsTr("ITU-R Rec. BT.470 M (Standard Gamut)"), qsTr("EBU Tech. 3213-E (Standard Gamut)"), qsTr("ITU-R Rec. BT.2020 (Wide Gamut)"), qsTr("Apple RGB (Wide Gamut)"), qsTr("Adobe RGB (Wide Gamut)"), qsTr("ProPhoto RGB (Wide Gamut)"), qsTr("CIE 1931 RGB primaries (Wide Gamut)"), qsTr("DCI-P3 (Wide Gamut)"), qsTr("DCI-P3 with D65 white point (Wide Gamut)"), qsTr("Panasonic V-Gamut (Wide Gamut)"), qsTr("Sony S-Gamut (Wide Gamut)"), qsTr("Traditional film primaries with Illuminant C (Wide Gamut)"), qsTr("ACES Primaries #0 (Wide Gamut)"), qsTr("ACES Primaries #1 (Wide Gamut)")]
                currentIndex: Chiaki.settings.displayTargetPrim
                onActivated: index => Chiaki.settings.displayTargetPrim = index
            }

            C.DefaultLabel {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Default: Auto")
            }

            Label {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Target Transfer Characteristics")
            }

            C.ComboBox {
                Layout.fillWidth: true
                Layout.preferredWidth: displayGrid.controlWidth
                model: [qsTr("Auto"), qsTr("ITU-R Rec. BT.1886 (SDR)"), qsTr("IEC 61966-2-4 sRGB (SDR)"), qsTr("Linear light content (SDR)"), qsTr("IPure power gamma 1.8 (SDR)"), qsTr("Pure power gamma 2.0 (SDR)"), qsTr("Pure power gamma 2.2 (SDR)"), qsTr("Pure power gamma 2.4 (SDR)"), qsTr("Pure power gamma 2.6 (SDR)"), qsTr("Pure power gamma 2.8 (SDR)"), qsTr("ProPhoto RGB (SDR)"), qsTr("Digital Cinema Distribution Master (SDR)"), qsTr("ITU-R BT.2100 PQ / SMPTE ST2048 (HDR)"), qsTr("ITU-R BT.2100 HLG / ARIB STD-B67 (HDR)"), qsTr("Panasonic V-Log (HDR)"), qsTr("Sony S-Log1 (HDR)"), qsTr("Sony S-Log2 (HDR)")]
                currentIndex: Chiaki.settings.displayTargetTrc
                onActivated: index => Chiaki.settings.displayTargetTrc = index
            }

            C.DefaultLabel {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Default: Auto")
            }

            Label {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Target Peak")
            }

            C.ComboBox {
                id: targetPeakChoice
                Layout.fillWidth: true
                Layout.preferredWidth: displayGrid.controlWidth
                model: [qsTr("Auto"), qsTr("Numeric Value")]
                currentIndex: {
                    if(Chiaki.settings.displayTargetPeak == 0)
                        0;
                    else
                        1;
                }
                onActivated: index => {
                    if(index == 0)
                        Chiaki.settings.displayTargetPeak = 0;
                    else if(index == 1)
                        Chiaki.settings.displayTargetPeak = 1000;
                }
            }

            C.DefaultLabel {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Default: Auto")
            }

            Label {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Target Peak Value")
                visible: targetPeakChoice.currentIndex == 1
            }
            
            C.Slider {
                id: targetPeakValue
                Layout.fillWidth: true
                Layout.preferredWidth: displayGrid.controlWidth - displayGrid.valueRoom
                Layout.rightMargin: displayGrid.valueRoom
                from: 10
                to: 10000
                stepSize: 10
                value: Chiaki.settings.displayTargetPeak
                onMoved: Chiaki.settings.displayTargetPeak = value

                Label {
                    anchors {
                        left: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: Math.round(10 * root.ui)
                    }
                    text: parent.value + qsTr(" nits")
                }
                visible: targetPeakChoice.currentIndex == 1
            }

            C.DefaultLabel {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Default: 1000 nits")
                defaultValue: 1000
                visible: targetPeakChoice.currentIndex == 1
            }

            Label {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Target Contrast")
            }

            C.ComboBox {
                id: targetContrastChoice
                Layout.fillWidth: true
                Layout.preferredWidth: displayGrid.controlWidth
                lastInFocusChain: currentIndex != 2
                model: [qsTr("Auto"), qsTr("Infinity"), qsTr("Numeric Value")]
                currentIndex: {
                    if(Chiaki.settings.displayTargetContrast == -1)
                        1;
                    else if(Chiaki.settings.displayTargetContrast == 0)
                        0;
                    else
                        2;
                }
                onActivated: index => {
                    if(index == 0)
                        Chiaki.settings.displayTargetContrast = 0;
                    else if(index == 1)
                        Chiaki.settings.displayTargetContrast = -1;
                    else if(index == 2)
                        Chiaki.settings.displayTargetContrast = 1000;
                }
            }

            C.DefaultLabel {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Default: Auto")
            }

            Label {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Target Contrast Value")
                visible: targetContrastChoice.currentIndex == 2
            }
            
            C.Slider {
                id: targetContrastValue
                Layout.fillWidth: true
                Layout.preferredWidth: displayGrid.controlWidth - displayGrid.valueRoom
                Layout.rightMargin: displayGrid.valueRoom
                from: 10
                to: 1000000
                stepSize: 1000
                value: Chiaki.settings.displayTargetContrast
                onMoved: Chiaki.settings.displayTargetContrast = value

                Label {
                    anchors {
                        left: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: Math.round(10 * root.ui)
                    }
                    text: parent.value
                }
                visible: targetContrastChoice.currentIndex == 2
                lastInFocusChain: true
            }

            C.DefaultLabel {
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                text: qsTr("Default: 1000")
                defaultValue: 1000
                visible: targetContrastChoice.currentIndex == 2
            }
        }
    }
}