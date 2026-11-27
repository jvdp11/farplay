import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

import org.streetpea.chiaking

import "controls" as C

// The menu over a running stream, in the manner of the console's own: the
// bottom of the picture sinks into the dark and a dock of round buttons
// stands on it. Left and right walk the dock; a button with several choices
// opens them as a card above itself, where up and down choose and left and
// right move a slider. Back closes the card, then the menu.
FocusScope {
    id: menu
    property Item initialFocusItem: keys
    // Set by whoever hosts the menu, so the buttons rise each time it opens.
    property bool active: true
    readonly property real u: root.ui
    // The room the menu wants: the dock and the tallest card above it. A host
    // that gives less still gets all of it, standing on the host's bottom edge.
    readonly property int stageHeight: Math.round(580 * u)
    readonly property bool zoomed: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom
    readonly property bool custom: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
    readonly property bool micUsable: !!Chiaki.session && Chiaki.session.connected
    readonly property bool micOn: micUsable && !Chiaki.session.muted

    // The dock, left to right, and which of its buttons open a card.
    readonly property var names: ["volume", "mic", "fit", "quality", "display", "window", "end"]
    readonly property var actions: [volumeAction, micAction, fitAction, qualityAction, displayAction, windowAction, endAction]
    readonly property var cards: ({ volume: volumeCard, fit: fitCard, quality: qualityCard })
    property int dockIndex: 0
    property string card: ""
    property int cardIndex: 0

    readonly property var fits: [
        { value: ChiakiWindow.VideoMode.Normal, text: qsTr("Normal") },
        { value: ChiakiWindow.VideoMode.Zoom, text: qsTr("Zoom") },
        { value: ChiakiWindow.VideoMode.Stretch, text: qsTr("Stretch") }
    ]
    readonly property var presets: [
        { value: ChiakiWindow.VideoPreset.Default, text: qsTr("Default") },
        { value: ChiakiWindow.VideoPreset.HighQuality, text: qsTr("High Quality") },
        { value: ChiakiWindow.VideoPreset.HighQualitySpatial, text: qsTr("HQ + Spatial") },
        { value: ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial, text: qsTr("HQ + Advanced Spatial") },
        { value: ChiakiWindow.VideoPreset.Custom, text: qsTr("Custom") }
    ]
    readonly property int fitIndex: fits.findIndex(fit => fit.value == Chiaki.window.videoMode)
    readonly property int presetIndex: presets.findIndex(preset => preset.value == Chiaki.window.videoPreset)
    // The zoom factor's slider is the fit card's last row, the renderer's settings the quality card's.
    readonly property int cardRows: card === "fit" ? (zoomed ? 4 : 3) : card === "quality" ? (custom ? 6 : 5) : 1
    readonly property string zoomText: {
        const value = Chiaki.window.ZoomFactor;
        return value <= -1 ? qsTr("No Black Bars")
             : value >= 0 ? qsTr("%1 x").arg((value + 1).toFixed(2))
             : qsTr("%1 x").arg(value.toFixed(2));
    }

    signal closeRequested()
    signal endRequested()
    signal displaySettingsRequested()
    signal placeboSettingsRequested()

    // Set by the host when the menu returns from a panel it opened: the cursor stays where it was.
    property bool resume: false
    onActiveChanged: {
        if (active) {
            card = "";
            if (!resume)
                dockIndex = 0;
            resume = false;
        }
    }
    // A row can leave while the cursor is on it, as the zoom factor does with zoom.
    onCardRowsChanged: cardIndex = Math.min(cardIndex, cardRows - 1)

    function setPreset(preset) {
        Chiaki.window.videoPreset = preset;
        Chiaki.settings.videoPreset = preset;
    }
    function setVolume(value) {
        Chiaki.settings.audioVolume = Math.round(Math.max(0, Math.min(128, value)));
    }
    function setZoomFactor(value) {
        const rounded = Math.round(Math.max(-1, Math.min(4, value)) * 100) / 100;
        Chiaki.window.ZoomFactor = rounded;
        Chiaki.settings.sZoomFactor = rounded;
    }
    function openCard(name) {
        card = name;
        cardIndex = name === "fit" ? Math.max(0, fitIndex) : name === "quality" ? Math.max(0, presetIndex) : 0;
    }
    // What back does: out of the card first, then out of the menu.
    function back() {
        if (card !== "") {
            card = "";
            root.tick(2);
        } else {
            closeRequested();
        }
    }
    function walk(step) {
        const next = Math.max(0, Math.min(actions.length - 1, dockIndex + step));
        if (next === dockIndex)
            return;
        dockIndex = next;
        root.tick(0);
    }
    function activate(index) {
        dockIndex = index;
        if (!actions[index].enabled)
            return;
        const name = names[index];
        root.tick(1);
        if (cards[name]) {
            if (card === name)
                card = "";
            else
                openCard(name);
            return;
        }
        card = "";
        switch (name) {
        case "mic":
            Chiaki.session.muted = !Chiaki.session.muted;
            break;
        case "display":
            displaySettingsRequested();
            break;
        case "window":
            Chiaki.window.toggleFullscreen();
            break;
        case "end":
            endRequested();
            break;
        }
    }
    function onSlider() {
        return card === "volume" || (card === "fit" && cardIndex === 3);
    }
    function nudge(steps) {
        if (card === "volume")
            setVolume(Chiaki.settings.audioVolume + steps * 4);
        else
            setZoomFactor(Chiaki.window.ZoomFactor + steps * 0.05);
    }
    function applyRow(index) {
        cardIndex = index;
        root.tick(1);
        if (card === "fit" && index < fits.length)
            Chiaki.window.videoMode = fits[index].value;
        else if (card === "quality" && index < presets.length)
            setPreset(presets[index].value);
        else if (card === "quality")
            placeboSettingsRequested();
        else
            card = "";
    }
    function handleKey(key) {
        if (key === Qt.Key_Escape) {
            back();
            return true;
        }
        if (key === Qt.Key_Menu) {
            closeRequested();
            return true;
        }
        const confirm = key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space;
        if (card === "") {
            if (key === Qt.Key_Left)
                walk(-1);
            else if (key === Qt.Key_Right)
                walk(1);
            else if (confirm || (key === Qt.Key_Up && cards[names[dockIndex]]))
                activate(dockIndex);
            else
                return false;
            return true;
        }
        if (confirm) {
            applyRow(cardIndex);
            return true;
        }
        const step = key === Qt.Key_Left || key === Qt.Key_Down ? -1 : key === Qt.Key_Right || key === Qt.Key_Up ? 1 : 0;
        if (step === 0)
            return false;
        const sideways = key === Qt.Key_Left || key === Qt.Key_Right;
        if (card === "volume" || (sideways && onSlider())) {
            nudge(step);
        } else if (!sideways) {
            // Up is the row above, which is the one before.
            const next = Math.max(0, Math.min(cardRows - 1, cardIndex - step));
            if (next !== cardIndex) {
                cardIndex = next;
                root.tick(0);
            }
        }
        return true;
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => event.accepted = menu.handleKey(event.key)
    }

    // For screenshots: CHIAKI_NG_LOOK=menu:at=3 puts the focus on the fourth
    // button, menu:card=quality opens a card, and custom, zoom and row=N set
    // the preset, the fit and the row the cursor is on.
    Timer {
        interval: 1200
        running: lookView.startsWith("menu:")
        onTriggered: {
            const parts = lookView.split(":").slice(1);
            for (const part of parts) {
                if (part === "custom")
                    Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Custom;
                else if (part === "zoom")
                    Chiaki.window.videoMode = ChiakiWindow.VideoMode.Zoom;
            }
            for (const part of parts) {
                if (part.startsWith("at=")) {
                    menu.dockIndex = parseInt(part.slice(3));
                } else if (part.startsWith("card=")) {
                    menu.dockIndex = menu.names.indexOf(part.slice(5));
                    menu.openCard(part.slice(5));
                } else if (part.startsWith("row=")) {
                    menu.cardIndex = parseInt(part.slice(4));
                }
            }
        }
    }

    Item {
        id: stage
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: Math.max(menu.height, menu.stageHeight)

        // The picture sinks into the dark, deepest where the dock stands.
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha("#05050a", 0.0) }
                GradientStop { position: 0.35; color: Qt.alpha("#05050a", 0.42) }
                GradientStop { position: 0.68; color: Qt.alpha("#05050a", 0.80) }
                GradientStop { position: 1.0; color: Qt.alpha("#05050a", 0.95) }
            }

            // A click beside everything is a step back.
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onClicked: menu.back()
            }
        }

        // A wash of the theme's colour rising from the bottom edge.
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: Math.round(parent.height * 0.4)
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.alpha(theme.accent, 0.22) }
            }
        }

        // Who, and how well: a quiet row that makes way for an open card.
        Row {
            id: stats
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: dock.top
                bottomMargin: Math.round(20 * menu.u)
            }
            spacing: Math.round(8 * menu.u)
            opacity: menu.card === "" ? 1.0 : 0.0
            // Narrow windows get the row whole, only smaller.
            scale: Math.min(1.0, (stage.width - Math.round(32 * menu.u)) / Math.max(1, width))
            transformOrigin: Item.Bottom

            Behavior on opacity { NumberAnimation { duration: 140 } }

            component Stat: Rectangle {
                default property alias content: statRow.data
                height: Math.round(34 * menu.u)
                width: statRow.width + Math.round(28 * menu.u)
                radius: height / 2
                color: Qt.alpha("white", 0.07)
                border.width: 1
                border.color: Qt.alpha("white", 0.12)

                Row {
                    id: statRow
                    anchors.centerIn: parent
                    spacing: Math.round(7 * menu.u)
                }
            }

            Stat {
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(9 * menu.u)
                    height: width
                    radius: width / 2
                    color: !Chiaki.session ? Qt.alpha("white", 0.4) : Chiaki.session.connected ? theme.colors.green : theme.colors.orange
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    textFormat: Text.StyledText
                    color: Qt.alpha("white", 0.85)
                    font.pixelSize: Math.round(14 * menu.u)
                    text: {
                        if (!Chiaki.session)
                            return qsTr("No session");
                        const host = Chiaki.settings.streamerMode ? qsTr("hidden") : Chiaki.session.host;
                        return (Chiaki.session.connected ? qsTr("Connected to <b>%1</b>") : qsTr("Connecting to <b>%1</b>")).arg(host);
                    }
                }
            }

            Repeater {
                model: [
                    {
                        value: Chiaki.session ? Chiaki.session.measuredBitrate.toFixed(1) : "–",
                        label: qsTr("Mbps"),
                        color: "white",
                        shown: true
                    },
                    {
                        value: (((Chiaki.session && isFinite(Chiaki.session.averagePacketLoss)) ? Chiaki.session.averagePacketLoss : 0) * 100).toFixed(1) + "%",
                        label: qsTr("packet loss"),
                        color: Chiaki.session && Chiaki.session.averagePacketLoss > 0.001 ? theme.colors.red : "white",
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
                        color: Chiaki.session && Chiaki.session.networkPathSuspicious ? theme.colors.orange : "white",
                        shown: !!Chiaki.session && Chiaki.session.measuredRtt > 0
                    },
                    {
                        value: Chiaki.session ? Chiaki.session.streamHeight + "p" : "–",
                        label: Chiaki.session && Chiaki.session.autoQualityLowered ? qsTr("lowered for this connection") : qsTr("stream"),
                        color: Chiaki.session && Chiaki.session.autoQualityLowered ? theme.colors.orange : "white",
                        shown: !!Chiaki.session && Chiaki.session.streamHeight > 0
                    },
                    {
                        value: qsTr("Slow route"),
                        label: qsTr("check for a VPN carrying local traffic"),
                        color: theme.colors.orange,
                        shown: !!Chiaki.session && Chiaki.session.networkPathSuspicious
                    }
                ]

                Stat {
                    required property var modelData
                    visible: modelData.shown

                    Text {
                        id: statValue
                        text: modelData.value
                        color: modelData.color
                        font.pixelSize: Math.round(15 * menu.u)
                        font.bold: true
                    }

                    Text {
                        anchors.baseline: statValue.baseline
                        text: modelData.label
                        color: Qt.alpha("white", 0.55)
                        font.pixelSize: Math.round(13 * menu.u)
                    }
                }
            }
        }

        // The dock the buttons stand in.
        Rectangle {
            id: dock
            // Small enough for all seven to fit in a narrow window.
            readonly property real buttonSize: Math.round(Math.min(72 * menu.u, (stage.width - 110 * menu.u) / (menu.actions.length * 1.7)))
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Math.round((closeHint.visible ? 70 : 40) * menu.u)
            }
            width: dockRow.implicitWidth + Math.round(56 * menu.u)
            height: dockRow.implicitHeight + Math.round(48 * menu.u)
            radius: Math.round(32 * menu.u)
            color: Qt.alpha("white", 0.07)
            border.width: 1
            border.color: Qt.alpha("white", 0.16)

            // Clicks on the dock itself don't close anything.
            MouseArea { anchors.fill: parent }

            // A thin line of light along the top edge.
            Rectangle {
                anchors {
                    top: parent.top
                    horizontalCenter: parent.horizontalCenter
                }
                width: parent.width - parent.radius * 2
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: Qt.alpha("white", 0.55) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            RowLayout {
                id: dockRow
                anchors.centerIn: parent
                spacing: 0

                component DockAction: C.RoundAction {
                    readonly property int index: menu.actions.indexOf(this)
                    size: dock.buttonSize
                    labelSize: Math.round(14 * menu.u)
                    reserveDetail: true
                    shown: menu.active
                    order: Math.max(0, index)
                    focused: menu.dockIndex === index
                    onClicked: menu.activate(index)
                }

                DockAction {
                    id: volumeAction
                    symbol: "speaker"
                    text: qsTr("Volume")
                    detail: ((Chiaki.settings.audioVolume / 128.0) * 100).toFixed(0) + "%"
                }

                DockAction {
                    id: micAction
                    symbol: menu.micOn ? "mic" : "micoff"
                    text: qsTr("Microphone")
                    detail: menu.micOn ? qsTr("On") : qsTr("Muted")
                    enabled: menu.micUsable
                }

                DockAction {
                    id: fitAction
                    symbol: "fit"
                    text: qsTr("Screen Fit")
                    detail: menu.fitIndex >= 0 ? menu.fits[menu.fitIndex].text : ""
                }

                DockAction {
                    id: qualityAction
                    symbol: "sparkle"
                    text: qsTr("Quality")
                    detail: menu.presetIndex >= 0 ? menu.presets[menu.presetIndex].text : ""
                }

                DockAction {
                    id: displayAction
                    symbol: "display"
                    text: qsTr("Display")
                }

                // Says what it will do, not what is.
                DockAction {
                    id: windowAction
                    symbol: Chiaki.window.fullscreen ? "window" : "expand"
                    text: Chiaki.window.fullscreen ? qsTr("Windowed") : qsTr("Fullscreen")
                }

                DockAction {
                    id: endAction
                    symbol: "power"
                    text: qsTr("End Session")
                }
            }
        }

        // Without a controller, say how to leave.
        Row {
            id: closeHint
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: dock.bottom
                topMargin: Math.round(16 * menu.u)
            }
            spacing: Math.round(8 * menu.u)
            visible: Chiaki.controllers.length === 0

            C.KeyHint {
                anchors.verticalCenter: parent.verticalCenter
                key: "Esc"
                color: "white"
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: menu.card === "" ? qsTr("Close") : qsTr("Back")
                color: Qt.alpha("white", 0.7)
                font.pixelSize: Math.round(14 * menu.u)
            }
        }

        // A card of choices, standing over the button it belongs to.
        component Card: Rectangle {
            id: cardBox
            required property string name
            required property Item button
            property string title: ""
            default property alias content: cardColumn.data
            readonly property bool open: menu.card === name
            readonly property real wanted: dock.x + dockRow.x + button.x + (button.width - width) / 2
            readonly property real edge: Math.round(16 * menu.u)

            x: Math.round(Math.max(edge, Math.min(stage.width - width - edge, wanted)))
            y: dock.y - height - Math.round(16 * menu.u)
            width: cardColumn.implicitWidth + Math.round(28 * menu.u)
            height: cardColumn.implicitHeight + Math.round(28 * menu.u)
            radius: Math.round(root.corner * 1.6)
            color: Qt.alpha("#16161e", 0.96)
            border.width: 1
            border.color: Qt.alpha("white", 0.18)
            opacity: open ? 1.0 : 0.0
            visible: opacity > 0
            scale: open ? 1.0 : 0.94
            transformOrigin: Item.Bottom

            Behavior on opacity { NumberAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

            // Clicks between the rows don't close the card.
            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: cardColumn
                anchors.centerIn: parent
                spacing: Math.round(4 * menu.u)

                Text {
                    Layout.leftMargin: Math.round(14 * menu.u)
                    Layout.topMargin: Math.round(2 * menu.u)
                    Layout.bottomMargin: Math.round(8 * menu.u)
                    text: cardBox.title
                    color: Qt.alpha("white", 0.55)
                    font.pixelSize: Math.round(13 * menu.u)
                    font.bold: true
                    font.capitalization: Font.AllUppercase
                    font.letterSpacing: Math.round(1 * menu.u)
                }
            }
        }

        // One choice in a card. The cursor's row is white, like the dock's button in focus;
        // the choice in force carries a dot in the theme's colour.
        component ChoiceRow: Rectangle {
            id: choice
            property string text: ""
            property bool current: false
            property bool selected: false
            // Opens something instead of being a choice.
            property bool leads: false
            signal clicked()

            Layout.fillWidth: true
            implicitWidth: choiceLabel.implicitWidth + Math.round(78 * menu.u)
            implicitHeight: Math.round(44 * menu.u)
            radius: root.corner
            color: selected ? "white" : choiceMouse.containsMouse ? Qt.alpha("white", 0.10) : "transparent"

            Behavior on color { ColorAnimation { duration: 100 } }

            Text {
                id: choiceLabel
                anchors {
                    left: parent.left
                    leftMargin: Math.round(14 * menu.u)
                    verticalCenter: parent.verticalCenter
                }
                text: choice.text
                color: choice.selected ? "#14141c" : "white"
                font.pixelSize: Math.round(16 * menu.u)
                font.bold: choice.selected
            }

            Rectangle {
                anchors {
                    right: parent.right
                    rightMargin: Math.round(16 * menu.u)
                    verticalCenter: parent.verticalCenter
                }
                visible: choice.current
                width: Math.round(10 * menu.u)
                height: width
                radius: width / 2
                color: theme.accent
                // A dark rim keeps a pale accent visible on the white row.
                border.width: choice.selected ? 1 : 0
                border.color: Qt.alpha("#14141c", 0.5)
            }

            Text {
                anchors {
                    right: parent.right
                    rightMargin: Math.round(16 * menu.u)
                    verticalCenter: parent.verticalCenter
                }
                visible: choice.leads
                text: "›"
                color: choice.selected ? "#14141c" : Qt.alpha("white", 0.6)
                font.pixelSize: Math.round(20 * menu.u)
            }

            MouseArea {
                id: choiceMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: choice.clicked()
            }
        }

        // A value in a card: a track, and what it stands at.
        component SlideRow: Rectangle {
            id: slide
            property string text: ""
            property string valueText: ""
            property real from: 0
            property real to: 1
            property real value: 0
            property bool selected: false
            readonly property real position: to > from ? Math.max(0, Math.min(1, (value - from) / (to - from))) : 0
            readonly property color ink: selected ? "#14141c" : "white"
            signal moved(real value)
            signal pressed()
            signal stepped(int steps)

            Layout.fillWidth: true
            implicitWidth: slideRow.implicitWidth + Math.round(28 * menu.u)
            implicitHeight: Math.round(44 * menu.u)
            radius: root.corner
            color: selected ? "white" : "transparent"

            Behavior on color { ColorAnimation { duration: 100 } }

            RowLayout {
                id: slideRow
                anchors {
                    fill: parent
                    leftMargin: Math.round(14 * menu.u)
                    rightMargin: Math.round(14 * menu.u)
                }
                spacing: Math.round(14 * menu.u)

                Text {
                    visible: text !== ""
                    text: slide.text
                    color: slide.ink
                    font.pixelSize: Math.round(16 * menu.u)
                    font.bold: slide.selected
                }

                Item {
                    id: track
                    Layout.fillWidth: true
                    implicitWidth: Math.round(200 * menu.u)
                    implicitHeight: Math.round(24 * menu.u)

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: Math.round(6 * menu.u)
                        radius: height / 2
                        color: Qt.alpha(slide.ink, 0.22)

                        Rectangle {
                            width: Math.max(height, slide.position * parent.width)
                            height: parent.height
                            radius: height / 2
                            color: theme.accent
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: slide.position * (parent.width - width)
                        width: Math.round(18 * menu.u)
                        height: width
                        radius: width / 2
                        color: slide.ink
                    }

                    MouseArea {
                        anchors {
                            fill: parent
                            margins: -Math.round(10 * menu.u)
                        }
                        function set(mouse) {
                            const p = Math.max(0, Math.min(1, (mouse.x + anchors.margins) / track.width));
                            slide.moved(slide.from + p * (slide.to - slide.from));
                        }
                        onPressed: mouse => { slide.pressed(); set(mouse); }
                        onPositionChanged: mouse => set(mouse)
                        onWheel: wheel => slide.stepped(wheel.angleDelta.y > 0 ? 1 : -1)
                    }
                }

                Text {
                    // Wide enough for the longest value, so the card doesn't breathe.
                    Layout.preferredWidth: Math.max(implicitWidth, Math.round(52 * menu.u))
                    text: slide.valueText
                    color: Qt.alpha(slide.ink, 0.75)
                    font.pixelSize: Math.round(15 * menu.u)
                    horizontalAlignment: Text.AlignRight
                }
            }
        }

        Card {
            id: volumeCard
            name: "volume"
            button: volumeAction
            title: qsTr("Volume")

            SlideRow {
                selected: true
                from: 0
                to: 128
                value: Chiaki.settings.audioVolume
                valueText: ((value / 128.0) * 100).toFixed(0) + "%"
                onMoved: value => menu.setVolume(value)
                onStepped: steps => menu.setVolume(Chiaki.settings.audioVolume + steps * 4)
            }
        }

        Card {
            id: fitCard
            name: "fit"
            button: fitAction
            title: qsTr("Screen Fit")

            Repeater {
                model: menu.fits

                ChoiceRow {
                    required property var modelData
                    required property int index
                    text: modelData.text
                    current: menu.fitIndex === index
                    selected: fitCard.open && menu.cardIndex === index
                    onClicked: menu.applyRow(index)
                }
            }

            SlideRow {
                visible: menu.zoomed
                text: qsTr("Zoom")
                selected: fitCard.open && menu.cardIndex === 3
                from: -1
                to: 4
                value: Chiaki.window.ZoomFactor
                valueText: menu.zoomText
                onPressed: menu.cardIndex = 3
                onMoved: value => menu.setZoomFactor(value)
                onStepped: steps => menu.setZoomFactor(Chiaki.window.ZoomFactor + steps * 0.05)
            }
        }

        Card {
            id: qualityCard
            name: "quality"
            button: qualityAction
            title: qsTr("Picture Quality")

            Repeater {
                model: menu.presets

                ChoiceRow {
                    required property var modelData
                    required property int index
                    text: modelData.text
                    current: menu.presetIndex === index
                    selected: qualityCard.open && menu.cardIndex === index
                    onClicked: menu.applyRow(index)
                }
            }

            // The renderer's own settings only apply to the custom preset.
            ChoiceRow {
                visible: menu.custom
                text: qsTr("Renderer Settings…")
                leads: true
                selected: qualityCard.open && menu.cardIndex === 5
                onClicked: menu.applyRow(5)
            }
        }
    }
}
