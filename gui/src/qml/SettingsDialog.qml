import QtCore
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs

import org.streetpea.chiaking

import "controls" as C

DialogView {
    enum Console {
        PS4,
        PS5
    }
    property int selectedConsole: SettingsDialog.Console.PS5
    property bool quitControllerMapping: true
    // The width kept for a setting's name where rows are laid out one by one.
    readonly property real labelColumn: Math.round(220 * root.ui)
    id: dialog
    title: qsTr("Settings")
    description: ""
    hints: [
        { key: "←", pad: "←", text: qsTr("Sections") },
        { key: "PgUp", pad: "L1", text: qsTr("Previous") },
        { key: "PgDn", pad: "R1", text: qsTr("Next") }
    ]
    // Opens on the list of sections, like a console's settings.
    property bool openedOnce: false
    StackView.onActivated: {
        if (openedOnce)
            return;
        openedOnce = true;
        Qt.callLater(() => sections.forceActiveFocus(Qt.TabFocusReason));
    }
    buttonVisible: false
    Component.onCompleted: {
        // For screenshots: CHIAKI_NG_LOOK=settings:3 opens the fourth section.
        if (lookView.startsWith("settings:"))
            bar.currentIndex = parseInt(lookView.split(":")[1]);
        if (lookView === "about")
            Qt.callLater(aboutDialog.open);
    }
    function flickContainsItem(flick, item) {
        let current = item;
        while (current) {
            if (current === flick || current === flick.contentItem)
                return true;
            current = current.parent;
        }
        return false;
    }
    function flickVisibilityTarget(flick, item) {
        let current = item;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.parent === flick.contentItem)
                return current;
            if (current.parent && current.parent.parent === flick.contentItem)
                return current;
            current = current.parent;
        }
        return item;
    }
    function ensureItemVisibleInFlick(flick, item) {
        if (!flick || !item || !flickContainsItem(flick, item))
            return;
        const target = flickVisibilityTarget(flick, item);
        const top = target.mapToItem(flick.contentItem, 0, 0).y;
        const bottom = top + target.height;
        if (top < flick.contentY)
            flick.contentY = top;
        else if (bottom > flick.contentY + flick.height)
            flick.contentY = bottom - flick.height;
    }
    function itemIsInsideNestedScrollable(flick, item) {
        let current = item ? item.parent : null;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.contentY !== undefined && current.contentHeight !== undefined && current !== flick)
                return true;
            current = current.parent;
        }
        return false;
    }
    function nestedScrollableTarget(flick, item) {
        let current = item;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.contentY !== undefined && current.contentHeight !== undefined && current !== flick)
                return current;
            current = current.parent;
        }
        return item;
    }
    function ensureActiveFocusVisible() {
        const flick = activeSettingsFlick();
        const window = dialog.Window.window;
        if (!flick || !window || !window.activeFocusItem)
            return;
        const target = itemIsInsideNestedScrollable(flick, window.activeFocusItem)
            ? nestedScrollableTarget(flick, window.activeFocusItem)
            : window.activeFocusItem;
        ensureItemVisibleInFlick(flick, target);
    }
    function scrollFlickKeepingItemVisible(flick, item, delta) {
        if (!flick || !item)
            return;
        const maxContentY = Math.max(0, flick.contentHeight - flick.height);
        if (maxContentY <= 0)
            return;
        flick.contentY = Math.max(0, Math.min(maxContentY, flick.contentY + delta));
    }
    function focusCurrentTabFirstItem() {
        let item = null;
        switch (bar.currentIndex) {
        case 0: item = disconnectAction; break;
        case 1: item = hwDecoderCombo; break;
        case 2: item = consoleSelection; break;
        case 3: item = audioOutDevice; break;
        case 4: item = registerNewButton; break;
        case 5: item = resetAllKeys; break;
        case 6: item = controllerMappingChange; break;
        case 7: item = firstRemoteFocusableItem(); break;
        case 8: item = profile; break;
        }
        if (item)
            item.forceActiveFocus(Qt.TabFocusReason);
    }
    function activeSettingsFlick() {
        switch (bar.currentIndex) {
        case 0: return generalFlick;
        case 1: return videoFlick;
        case 2: return streamFlick;
        case 3: return audiowifiFlick;
        case 4: return consolesFlick;
        case 5: return keysFlick;
        case 6: return controllersFlick;
        case 7: return remoteFlick;
        case 8: return configFlick;
        default: return null;
        }
    }

    function firstRemoteFocusableItem() {
        if (openPsnLogin.visible)
            return openPsnLogin;
        if (resetPsnTokens.visible)
            return resetPsnTokens;
        if (holePunchGuessingCheckbox.visible)
            return holePunchGuessingCheckbox;
        if (portGuessCountSlider.visible)
            return portGuessCountSlider;
        if (portGuessSocketSlider.visible)
            return portGuessSocketSlider;
        return remoteFlick;
    }
    Keys.onPressed: (event) => {
        if (event.modifiers)
            return;
        switch (event.key) {
        case Qt.Key_Left:
            // Left out of a setting goes back to the list of sections.
            if (!sections.activeFocus) {
                sections.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_PageUp:
            bar.decrementCurrentIndex();
            event.accepted = true;
            break;
        case Qt.Key_PageDown:
            bar.incrementCurrentIndex();
            event.accepted = true;
            break;
        case Qt.Key_Up:
        {
            const flick = activeSettingsFlick();
            if (!flick || flick.contentHeight <= flick.height || flick.contentY <= 0.001)
                return;
            flick.flick(0, 500);
            event.accepted = true;
            break;
        }
        case Qt.Key_Down:
        {
            const flick = activeSettingsFlick();
            if (!flick || flick.contentHeight <= flick.height || flick.contentY >= flick.contentHeight - flick.height - 0.001)
                return;
            flick.flick(0, -500);
            event.accepted = true;
            break;
        }
        }
    }

    Item {
        // The sections run down the side. The tab bar stays as the keeper of
        // the current section, out of sight.
        ListView {
            id: sections
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: parent.left
                topMargin: Math.round(24 * root.ui)
                leftMargin: Math.round(Math.max(32 * root.ui, dialog.width * 0.04))
            }
            width: Math.round(300 * root.ui)
            model: bar.count
            currentIndex: bar.currentIndex
            spacing: Math.round(4 * root.ui)
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            // Up and down choose a section; right or the confirm button steps into it.
            Keys.onUpPressed: bar.decrementCurrentIndex()
            Keys.onDownPressed: bar.incrementCurrentIndex()
            Keys.onRightPressed: dialog.focusCurrentTabFirstItem()
            Keys.onReturnPressed: dialog.focusCurrentTabFirstItem()
            delegate: C.SectionButton {
                required property int index
                width: sections.width
                text: bar.itemAt(index).text
                selected: bar.currentIndex === index
                listFocused: sections.activeFocus
                onClicked: {
                    bar.currentIndex = index;
                    sections.forceActiveFocus(Qt.TabFocusReason);
                }
            }
        }

        TabBar {
            id: bar
            visible: false
            TabButton {
                id: general
                text: qsTr("General")
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                id: video
                text: qsTr("Video")
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                id: stream
                text: qsTr("Stream")
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Sound & Network")
                id: audio
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Consoles")
                id: consoles
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Keyboard")
                id: keys
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Controllers")
                id: controllers
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("PlayStation Network")
                id: remote
                focusPolicy: Qt.NoFocus
            }

            TabButton {
                text: qsTr("Profiles & Logs")
                id: config
                focusPolicy: Qt.NoFocus
            }
        }

        // The section's name and what it covers.
        readonly property var blurbs: [
            qsTr("How sessions end, and what Farplay shows about you."),
            qsTr("How the stream is decoded and drawn on this computer."),
            qsTr("What the console sends: resolution, frame rate, bitrate and codec."),
            qsTr("Speakers, microphone, and how connection trouble is handled."),
            qsTr("The consoles paired with Farplay."),
            qsTr("Play with the keyboard: which key is which button."),
            qsTr("Button mapping, touchpad emulation and haptics."),
            qsTr("Your PSN sign-in, for registering without a code and playing away from home."),
            qsTr("Separate setups per person, backups, and troubleshooting.")
        ]

        Rectangle {
            id: panel
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: sections.right
                right: parent.right
                topMargin: Math.round(24 * root.ui)
                bottomMargin: Math.round(20 * root.ui)
                leftMargin: Math.round(28 * root.ui)
                rightMargin: Math.round(Math.max(32 * root.ui, dialog.width * 0.04))
            }
            radius: root.corner
            color: Qt.alpha(theme.background, 0.55)
            border.color: theme.border
        }

        ColumnLayout {
            id: sectionHeading
            anchors {
                top: panel.top
                left: panel.left
                right: panel.right
                topMargin: Math.round(28 * root.ui)
                leftMargin: Math.round(40 * root.ui)
                rightMargin: Math.round(40 * root.ui)
            }
            spacing: Math.round(6 * root.ui)

            Label {
                text: bar.currentItem ? bar.currentItem.text : ""
                font.pixelSize: Math.round(30 * root.ui)
                font.bold: true
            }

            Label {
                Layout.fillWidth: true
                text: parent.parent.blurbs[bar.currentIndex] || ""
                color: theme.muted
                font.pixelSize: Math.round(15 * root.ui)
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: Math.round(14 * root.ui)
                implicitHeight: 1
                color: theme.border
            }
        }

        ParallelAnimation {
            id: sectionIn
            NumberAnimation { target: sectionStack; property: "opacity"; from: 0.0; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
            NumberAnimation { target: sectionShift; property: "y"; from: Math.round(16 * root.ui); to: 0; duration: 260; easing.type: Easing.OutCubic }
            NumberAnimation { target: sectionHeading; property: "opacity"; from: 0.3; to: 1.0; duration: 200 }
        }

        StackLayout {
            id: sectionStack
            transform: Translate { id: sectionShift }
            anchors {
                top: sectionHeading.bottom
                left: panel.left
                right: panel.right
                rightMargin: 2
                bottom: panel.bottom
                bottomMargin: 2
            }
            currentIndex: bar.currentIndex
            onCurrentIndexChanged: {
                sectionIn.restart();
                // While the list has the focus, browsing sections keeps it there.
                if (sections.activeFocus)
                    return;
                dialog.focusCurrentTabFirstItem()
                Qt.callLater(dialog.ensureActiveFocusVisible)
            }

            Item {
                // General
                Flickable {
                    id: generalFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, generalLayout.width)
                    contentHeight: generalLayout.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: generalFlick.contentHeight > generalFlick.height
                    }
                    ColumnLayout {
                        id: generalLayout
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        spacing: Math.round(12 * root.ui)
                        GridLayout {
                            Layout.alignment: Qt.AlignLeft
                            columns: 3
                            rowSpacing: Math.round(12 * root.ui)
                            columnSpacing: Math.round(16 * root.ui)

                            Label {
                                // Sets the width of the names' column, here and in the rows below.
                                Layout.minimumWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("When You Disconnect")
                            }

                        C.ComboBox {
                            help: qsTr("What happens to the console when you end a session: leave it on, put it in rest mode, or ask each time.")
                            id: disconnectAction
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            firstInFocusChain: true
                            model: [qsTr("Leave Console On"), qsTr("Put Console in Rest Mode"), qsTr("Ask")]
                            currentIndex: Chiaki.settings.disconnectAction
                            onActivated: index => Chiaki.settings.disconnectAction = index
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Ask")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("When This Computer Sleeps")
                        }

                        C.ComboBox {
                            help: qsTr("What happens to the console when this computer goes to sleep during a session.")
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            model: [qsTr("Leave Console On"), qsTr("Put Console in Rest Mode")]
                            currentIndex: Chiaki.settings.suspendAction
                            onActivated: index => Chiaki.settings.suspendAction = index
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Leave Console On")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Steam Deck Haptics")
                            visible: (typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                        }

                        C.CheckBox {
                            help: qsTr("Plays the DualSense's detailed haptics through the Steam Deck's own motors. Feels better, sounds noisier.")
                            text: qsTr("Use the Steam Deck's motors for detailed haptics")
                            checked: {
                                if(typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                                    Chiaki.settings.steamDeckHaptics
                                else
                                    false
                            }
                            onToggled: Chiaki.settings.steamDeckHaptics = checked
                            visible: (typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                            visible: (typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Steam Deck Vertical")
                            visible: typeof Chiaki.settings.verticalDeck !== "undefined"
                        }

                        C.CheckBox {
                            help: qsTr("Reads motion controls correctly while the Steam Deck is held upright.")
                            text: qsTr("Hold the Steam Deck upright")
                            checked: {
                                if(typeof Chiaki.settings.verticalDeck !== "undefined")
                                    Chiaki.settings.verticalDeck
                                else
                                    false
                            }
                            onToggled: Chiaki.settings.verticalDeck = checked
                            visible: typeof Chiaki.settings.verticalDeck !== "undefined"
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                            visible: typeof Chiaki.settings.verticalDeck !== "undefined"
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Sound and Picture")
                        }

                        C.ComboBox {
                            help: qsTr("Turn off sound, picture, or both for a session, for example to use only the controller or only the audio.")
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            model: [qsTr("Audio and Video Enabled"), qsTr("Audio Disabled"), qsTr("Video Disabled"), qsTr("Audio and Video Disabled")]
                            currentIndex: Chiaki.settings.audioVideoDisabled
                            onActivated: index => Chiaki.settings.audioVideoDisabled = index
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Audio and Video Enabled")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Log Folder")
                        }

                        Label {
                            Layout.maximumWidth: Math.round(600 * root.ui)
                            text: Chiaki.settings.logDirectory
                            verticalAlignment: Text.AlignVCenter
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 10

                            C.Button {
                                help: qsTr("Opens the folder with Farplay's log files, which help when something goes wrong.")
                                id: openButton
                                anchors {
                                    left: parent.left
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: parent.paintedWidth + 20
                                }
                                text: qsTr("Open")
                                onClicked: Qt.openUrlExternally("file://" + parent.text);
                                Material.roundedScale: root.corner
                            }
                        }
                        Label {

                        }
                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Streamer Mode")
                        }
                        C.CheckBox {
                            help: qsTr("Hides addresses, console IDs and account details everywhere in the app, for when you share your screen.")
                            id: streamerMode
                            checked: Chiaki.settings.streamerMode
                            onToggled: Chiaki.settings.streamerMode = !Chiaki.settings.streamerMode
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Stream Menu Shortcut")
                        }
                        C.CheckBox {
                            help: qsTr("Lets a button combination on the controller open the stream menu during play. With a keyboard it is always Ctrl+O.")
                            id: streamMenu
                            checked: Chiaki.settings.streamMenuEnabled
                            onToggled: Chiaki.settings.streamMenuEnabled = !Chiaki.settings.streamMenuEnabled
                            KeyNavigation.priority: KeyNavigation.BeforeItem
                            KeyNavigation.up: streamerMode
                            KeyNavigation.left: streamMenu
                            KeyNavigation.right: streamMenu
                            KeyNavigation.down: {
                                if(streamMenuShortcut1.visible)
                                    streamMenuShortcut1
                                else
                                    streamMenu
                            }
                        }

                            Label {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: on")
                                color: theme.muted
                                font.pixelSize: Math.round(14 * root.ui)
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            visible: Chiaki.settings.streamMenuEnabled
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Stream Menu Buttons")
                            }

                        C.ComboBox {
                            help: qsTr("The buttons to press together to open the stream menu. Use up to four; leave the rest on Not Used.")
                            id: streamMenuShortcut1
                            Layout.preferredWidth: Math.round(148 * root.ui)
                            implicitContentWidthPolicy: ComboBox.WidestText
                            firstInFocusChain: false
                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                            currentIndex: Chiaki.settings.streamMenuShortcut1
                            onActivated: index => Chiaki.settings.streamMenuShortcut1 = index
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                            KeyNavigation.up: streamMenu
                            KeyNavigation.down: streamMenuShortcut1
                            KeyNavigation.left: streamMenuShortcut1
                            KeyNavigation.right: streamMenuShortcut2
                        }

                        C.ComboBox {
                            help: qsTr("The buttons to press together to open the stream menu. Use up to four; leave the rest on Not Used.")
                            id: streamMenuShortcut2
                            Layout.preferredWidth: Math.round(148 * root.ui)
                            implicitContentWidthPolicy: ComboBox.WidestText
                            firstInFocusChain: false
                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                            currentIndex: Chiaki.settings.streamMenuShortcut2
                            onActivated: index => Chiaki.settings.streamMenuShortcut2 = index
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                            KeyNavigation.up: streamMenu
                            KeyNavigation.down: streamMenuShortcut2
                            KeyNavigation.left: streamMenuShortcut1
                            KeyNavigation.right: streamMenuShortcut3
                        }

                        C.ComboBox {
                            help: qsTr("The buttons to press together to open the stream menu. Use up to four; leave the rest on Not Used.")
                            id: streamMenuShortcut3
                            Layout.preferredWidth: Math.round(148 * root.ui)
                            implicitContentWidthPolicy: ComboBox.WidestText
                            firstInFocusChain: false
                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                            currentIndex: Chiaki.settings.streamMenuShortcut3
                            onActivated: index => Chiaki.settings.streamMenuShortcut3 = index
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                            KeyNavigation.up: streamMenu
                            KeyNavigation.down: streamMenuShortcut3
                            KeyNavigation.left: streamMenuShortcut2
                            KeyNavigation.right: streamMenuShortcut4
                        }

                        C.ComboBox {
                            help: qsTr("The buttons to press together to open the stream menu. Use up to four; leave the rest on Not Used.")
                            id: streamMenuShortcut4
                            Layout.preferredWidth: Math.round(148 * root.ui)
                            implicitContentWidthPolicy: ComboBox.WidestText
                            firstInFocusChain: false
                            model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                            currentIndex: Chiaki.settings.streamMenuShortcut4
                            onActivated: index => Chiaki.settings.streamMenuShortcut4 = index
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                            KeyNavigation.up: streamMenu
                            KeyNavigation.down: streamMenuShortcut4
                            KeyNavigation.left: streamMenuShortcut3
                            KeyNavigation.right: streamMenuShortcut4
                        }

                            Label {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: L1 + R1 + L3 + R3")
                                color: theme.muted
                                font.pixelSize: Math.round(14 * root.ui)
                            }
                        }
                    }
                }
            }

            Item {
                // Video
                Flickable {
                    id: videoFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, videoGrid.width)
                    contentHeight: videoGrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: videoFlick.contentHeight > videoFlick.height
                    }
                    GridLayout {
                        id: videoGrid
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 20

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Hardware Decoder")
                        }

                    RowLayout {
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        spacing: 12

                        C.ComboBox {
                            help: qsTr("Decodes video on the graphics card. Auto picks the best one found; choose none to decode on the processor.")
                            id: hwDecoderCombo
                            Layout.preferredWidth: Math.round(220 * root.ui)
                            model: Chiaki.settings.availableDecoders
                            currentIndex: Math.max(0, model.indexOf(Chiaki.settings.decoder))
                            KeyNavigation.priority: KeyNavigation.BeforeItem
                            KeyNavigation.up: hwDecoderCombo
                            KeyNavigation.right: zeroCopyCheck
                            KeyNavigation.down: windowTypeCombo
                            onActivated: (index) => Chiaki.settings.decoder = index ? model[index] : ""
                        }

                        Label {
                            text: qsTr("Zero-Copy")
                        }

                        C.CheckBox {
                            help: qsTr("Hands decoded frames to the renderer without copying them. Faster, but turn it off if the picture is garbled.")
                            id: zeroCopyCheck
                            KeyNavigation.priority: KeyNavigation.BeforeItem
                            KeyNavigation.up: zeroCopyCheck
                            KeyNavigation.left: hwDecoderCombo
                            KeyNavigation.down: windowTypeCombo
                            checked: Chiaki.settings.useZeroCopy
                            onToggled: Chiaki.settings.useZeroCopy = checked
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: Auto")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Window Type")
                    }

                    C.ComboBox {
                        help: qsTr("How the stream fills the window: its own resolution, a custom one, fullscreen, zoomed to hide black bars, or stretched.")
                        id: windowTypeCombo
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        popup.width: Math.round(500 * root.ui)
                        model: [qsTr("Stream Resolution"), qsTr("Custom Resolution"), qsTr("Resizable Window"), qsTr("Fullscreen"), qsTr("Zoom (set in the stream menu)"), qsTr("Stretch")]
                        currentIndex: Chiaki.settings.windowType
                        onActivated: (index) => Chiaki.settings.windowType = index;
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: Fullscreen")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Custom Resolution Width")
                        visible: Chiaki.settings.windowType == 1
                    }

                    C.TextField {
                        help: qsTr("Window width in pixels when Window Type is Custom Resolution.")
                        id: customResolutionWidth
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        visible: Chiaki.settings.windowType == 1
                        text: Chiaki.settings.customResolutionWidth
                        Material.accent: text && !validate() ? Material.Red : undefined
                        onEditingFinished: {
                            if (validate()) {
                                Chiaki.settings.customResolutionWidth = parseInt(text);
                            } else {
                                Chiaki.settings.customResolutionWidth = 0;
                                text = "";
                            }
                        }
                        function validate() {
                            var num = parseInt(text);
                            return num >= 0 && num <= 9999;
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: 1920")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                        visible: Chiaki.settings.windowType == 1
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Custom Resolution Height")
                        visible: Chiaki.settings.windowType == 1
                    }

                    C.TextField {
                        help: qsTr("Window height in pixels when Window Type is Custom Resolution.")
                        id: customResolutionHeight
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        visible: Chiaki.settings.windowType == 1
                        text: Chiaki.settings.customResolutionHeight
                        Material.accent: text && !validate() ? Material.Red : undefined
                        onEditingFinished: {
                            if (validate()) {
                                Chiaki.settings.customResolutionHeight = parseInt(text);
                            } else {
                                Chiaki.settings.customResolutionHeight = 0;
                                text = "";
                            }
                        }
                        function validate() {
                            var num = parseInt(text);
                            return num >= 0 && num <= 9999;
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: 1080")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                        visible: Chiaki.settings.windowType == 1
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Double-click for Fullscreen")
                    }

                    C.CheckBox {
                        help: qsTr("Double-click the stream to enter or leave fullscreen.")
                        checked: Chiaki.settings.fullscreenDoubleClick
                        onToggled: Chiaki.settings.fullscreenDoubleClick = checked
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: off")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Hide Pointer While Playing")
                    }
                    C.CheckBox {
                        help: qsTr("Hides the mouse pointer over the stream once it stops moving.")
                        checked: Chiaki.settings.hideCursor
                        onToggled: Chiaki.settings.hideCursor = !Chiaki.settings.hideCursor
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: on")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Vertical Sync")
                    }

                    C.CheckBox {
                        help: qsTr("Waits for the display before showing a frame. Removes tearing, at the cost of a little input delay.")
                        checked: Chiaki.settings.vSyncEnabled
                        onClicked: {
                            Chiaki.settings.vSyncEnabled = checked
                            if (Chiaki.window.runtimeRendererBackend === 1 && Chiaki.settings.restartApplication())
                                Qt.quit()
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: off")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Render Preset")
                    }

                    C.ComboBox {
                        help: qsTr("Picture quality of the renderer. Higher presets sharpen and upscale more and need more graphics power.")
                        Layout.preferredWidth: Math.round(520 * root.ui)
                        model: [qsTr("Fast"), qsTr("Default"), qsTr("High Quality"), qsTr("High Quality + Spatial Upscaling"), qsTr("High Quality + Advanced Spatial Upscaling"), qsTr("Custom")]
                        currentIndex: Chiaki.settings.videoPreset
                        onActivated: (index) => {
                            Chiaki.settings.videoPreset = index;
                            switch (index) {
                            case 0: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Fast; break;
                            case 1: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Default; break;
                            case 2: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQuality; break;
                            case 3: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualitySpatial; break;
                            case 4: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial; break;
                            case 5: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Custom; break;
                            }
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: High Quality")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Frame Delivery")
                    }

                    C.ComboBox {
                        help: qsTr("Direct Mapping shows every frame as soon as it is decoded, for the lowest delay. Frame Queue paces frames evenly and allows the frame mixer.")
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("Direct Mapping"), qsTr("Frame Queue")]
                        currentIndex: Chiaki.settings.directFrameMapping ? 0 : 1
                        onActivated: (index) => {
                            const direct = index === 0;
                            if (direct === Chiaki.settings.directFrameMapping)
                                return;
                            Chiaki.settings.directFrameMapping = direct;
                            if (Chiaki.settings.restartApplication())
                                Qt.quit();
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: Direct Mapping")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Frame Mixer")
                    }

                    C.ComboBox {
                        help: qsTr("Blends frames when the stream and the display run at different rates. Only used with Frame Queue.")
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("None"), qsTr("Oversample"), qsTr("Hermite"), qsTr("Linear"), qsTr("Cubic")]
                        enabled: !Chiaki.settings.directFrameMapping
                        currentIndex: Chiaki.settings.directFrameMapping ? 0 : Chiaki.settings.placeboFrameMixer
                        onActivated: index => Chiaki.settings.placeboFrameMixer = index
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: None")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Renderer Backend")
                    }

                    C.ComboBox {
                        help: qsTr("The graphics API used to draw. Vulkan is faster and supports HDR; OpenGL is the fallback for older hardware. Applies after a restart.")
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("Vulkan"), qsTr("OpenGL")]
                        currentIndex: Chiaki.settings.rendererBackend
                        onActivated: (index) => {
                            if (index === Chiaki.settings.rendererBackend)
                                return;
                            Chiaki.settings.rendererBackend = index;
                            if (Chiaki.settings.restartApplication())
                                Qt.quit();
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: Vulkan")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Vulkan Deferred Swap")
                        visible: Chiaki.settings.rendererBackend == 0
                    }

                    C.CheckBox {
                        help: qsTr("Presents frames from a separate thread so a slow display never holds up decoding. Try it if the stream stutters.")
                        checked: Chiaki.settings.vulkanDeferredSwap
                        onToggled: Chiaki.settings.vulkanDeferredSwap = checked
                        visible: Chiaki.settings.rendererBackend == 0
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Default: off")
                        color: theme.muted
                        font.pixelSize: Math.round(14 * root.ui)
                        visible: Chiaki.settings.rendererBackend == 0
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Renderer Fine-tuning")
                        visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                    }

                    C.Button {
                        help: qsTr("Fine-tune scaling, debanding, dithering and tone mapping. Used when Render Preset is Custom.")
                        id: customRendererSettings
                        text: qsTr("Open")
                        onClicked: root.showPlaceboSettingsDialog()
                        Material.roundedScale: root.corner
                        visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                    }

                    Label { visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Display Settings")
                    }

                    C.Button {
                        help: qsTr("Tell the renderer what your display can show: color space, transfer curve, peak brightness and contrast.")
                        id: displaySettings
                        text: qsTr("Open")
                        onClicked: root.showDisplaySettingsDialog()
                        Material.roundedScale: root.corner
                        lastInFocusChain: true
                    }

                    Label {}
                    }
                }
            }

            Item {
                // Stream
                Flickable {
                    id: streamFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, streamGrid.width)
                    contentHeight: streamGrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: streamFlick.contentHeight > streamFlick.height
                    }
                    GridLayout {
                        id: streamGrid
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 20

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Settings For")
                        }


                    C.ComboBox {
                        help: qsTr("PS4 and PS5 keep separate stream settings. Choose which console's settings to edit.")
                        id: consoleSelection
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        Layout.alignment: Qt.AlignLeft
                        model: [qsTr("PS4"), qsTr("PS5")]
                        currentIndex: selectedConsole
                        onActivated: (index) => selectedConsole = index
                        firstInFocusChain: true
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                        KeyNavigation.down: {
                            if(selectedConsole == SettingsDialog.Console.PS4)
                                resolutionLocalPS4
                            else
                                resolutionLocalPS5

                        }

                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("")
                    }

                    Label {
                        Layout.alignment: Qt.AlignCenter
                        text: qsTr("Local")
                    }

                    Label {
                        Layout.alignment: Qt.AlignCenter
                        text: qsTr("Remote")
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Resolution")
                    }

                    C.ComboBox {
                        help: qsTr("Picture size of the stream. Local is used on your home network, Remote over the internet. 1080p needs a PS5 or PS4 Pro.")
                        id: resolutionLocalPS4
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p (PS5 and PS4 Pro)")]
                        currentIndex: Chiaki.settings.resolutionLocalPS4 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionLocalPS4 = index + 1
                            Chiaki.settings.bitrateLocalPS4 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.right: resolutionRemotePS4
                        KeyNavigation.down: fpsLocalPS4
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Picture size of the stream. Local is used on your home network, Remote over the internet. 1080p needs a PS5 or PS4 Pro.")
                        id: resolutionRemotePS4
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p (PS5 and PS4 Pro)")]
                        currentIndex: Chiaki.settings.resolutionRemotePS4 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionRemotePS4 = index + 1
                            Chiaki.settings.bitrateRemotePS4 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.left: resolutionLocalPS4
                        KeyNavigation.down: fpsRemotePS4
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Picture size of the stream. Local is used on your home network, Remote over the internet. 1080p needs a PS5 or PS4 Pro.")
                        id: resolutionLocalPS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p"), qsTr("1080p (Default)")]
                        currentIndex: Chiaki.settings.resolutionLocalPS5 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionLocalPS5 = index + 1
                            Chiaki.settings.bitrateLocalPS5 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.right: resolutionRemotePS5
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.down: fpsLocalPS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Picture size of the stream. Local is used on your home network, Remote over the internet. 1080p needs a PS5 or PS4 Pro.")
                        id: resolutionRemotePS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p")]
                        currentIndex: Chiaki.settings.resolutionRemotePS5 - 1
                        onActivated: (index) => {
                            Chiaki.settings.resolutionRemotePS5 = index + 1
                            Chiaki.settings.bitrateRemotePS5 = 0
                        }
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.left: resolutionLocalPS5
                        KeyNavigation.up: consoleSelection
                        KeyNavigation.down: fpsRemotePS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("FPS")
                    }

                    C.ComboBox {
                        help: qsTr("Frames per second of the stream. 60 is smoother; 30 needs half the bandwidth.")
                        id: fpsLocalPS4
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsLocalPS4 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsLocalPS4 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.up: resolutionLocalPS4
                        KeyNavigation.right: fpsRemotePS4
                        KeyNavigation.down: bitrateLocalPS4
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Frames per second of the stream. 60 is smoother; 30 needs half the bandwidth.")
                        id: fpsRemotePS4
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsRemotePS4 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsRemotePS4 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        KeyNavigation.up: resolutionRemotePS4
                        KeyNavigation.left: fpsLocalPS4
                        KeyNavigation.down: bitrateRemotePS4
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Frames per second of the stream. 60 is smoother; 30 needs half the bandwidth.")
                        id: fpsLocalPS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsLocalPS5 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsLocalPS5 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.up: resolutionLocalPS5
                        KeyNavigation.right: fpsRemotePS5
                        KeyNavigation.down: bitrateLocalPS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    C.ComboBox {
                        help: qsTr("Frames per second of the stream. 60 is smoother; 30 needs half the bandwidth.")
                        id: fpsRemotePS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                        currentIndex: (Chiaki.settings.fpsRemotePS5 / 30) - 1
                        onActivated: (index) => Chiaki.settings.fpsRemotePS5 = (index + 1) * 30
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        KeyNavigation.up: resolutionRemotePS5
                        KeyNavigation.left: fpsLocalPS5
                        KeyNavigation.down: bitrateRemotePS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Bitrate")
                    }

                    C.Slider {
                        help: qsTr("Data used per second of video. Higher looks cleaner but needs a faster, steadier connection. Lower it if the picture breaks up.")
                        id: bitrateLocalPS4
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionLocalPS4) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: Math.round(200 * root.ui)
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateLocalPS4 / 1000 ? (Chiaki.settings.bitrateLocalPS4 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateLocalPS4 = value * 1000;
                        KeyNavigation.up: fpsLocalPS4
                        KeyNavigation.down: bitrateLocalPS4
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            textFormat: Text.StyledText
                            text: qsTr("%1 Mbps").arg(parent.value) + " <font color=\"" + theme.muted + "\">" + qsTr("· default %1").arg(parent.bitrate.toFixed(0)) + "</font>"
                        }
                    }

                    C.Slider {
                        help: qsTr("Data used per second of video. Higher looks cleaner but needs a faster, steadier connection. Lower it if the picture breaks up.")
                        id: bitrateRemotePS4
                        visible: selectedConsole == SettingsDialog.Console.PS4
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionRemotePS4) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: Math.round(200 * root.ui)
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateRemotePS4 / 1000 ? (Chiaki.settings.bitrateRemotePS4 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateRemotePS4 = value * 1000;
                        KeyNavigation.up: fpsRemotePS4
                        KeyNavigation.down: bitrateRemotePS4
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        lastInFocusChain: true

                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            textFormat: Text.StyledText
                            text: qsTr("%1 Mbps").arg(parent.value) + " <font color=\"" + theme.muted + "\">" + qsTr("· default %1").arg(parent.bitrate.toFixed(0)) + "</font>"
                        }
                    }

                    C.Slider {
                        help: qsTr("Data used per second of video. Higher looks cleaner but needs a faster, steadier connection. Lower it if the picture breaks up.")
                        id: bitrateLocalPS5
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionLocalPS5) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: Math.round(200 * root.ui)
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateLocalPS5 / 1000 ? (Chiaki.settings.bitrateLocalPS5 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateLocalPS5 = value * 1000;
                        KeyNavigation.up: fpsLocalPS5
                        KeyNavigation.down: codecLocalPS5
                        KeyNavigation.priority: KeyNavigation.BeforeItem

                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            textFormat: Text.StyledText
                            text: qsTr("%1 Mbps").arg(parent.value) + " <font color=\"" + theme.muted + "\">" + qsTr("· default %1").arg(parent.bitrate.toFixed(0)) + "</font>"
                        }
                    }

                    C.Slider {
                        help: qsTr("Data used per second of video. Higher looks cleaner but needs a faster, steadier connection. Lower it if the picture breaks up.")
                        id: bitrateRemotePS5
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        property var bitrate: {
                            var rate = 0;
                            switch (Chiaki.settings.resolutionRemotePS5) {
                            case 1: rate = 2; break; // 360p
                            case 2: rate = 6; break; // 540p
                            case 3: rate = 10; break; // 720p
                            case 4: rate = 15; break; // 1080p
                            }
                            return rate;
                        }
                        Layout.preferredWidth: Math.round(200 * root.ui)
                        from: 2
                        to: 100
                        stepSize: 1
                        value: Chiaki.settings.bitrateRemotePS5 / 1000 ? (Chiaki.settings.bitrateRemotePS5 / 1000) : bitrate
                        onMoved: Chiaki.settings.bitrateRemotePS5 = value * 1000;
                        KeyNavigation.up: fpsRemotePS5
                        KeyNavigation.down: codecRemotePS5
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        lastInFocusChain: true

                        Label {
                            anchors {
                                left: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 10
                            }
                            textFormat: Text.StyledText
                            text: qsTr("%1 Mbps").arg(parent.value) + " <font color=\"" + theme.muted + "\">" + qsTr("· default %1").arg(parent.bitrate.toFixed(0)) + "</font>"
                        }
                    }

                    Label {
                        Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                        text: qsTr("Codec")
                        visible: selectedConsole == SettingsDialog.Console.PS5
                    }

                    C.ComboBox {
                        help: qsTr("How the video is compressed. H265 looks better at the same bitrate and H265 HDR adds high dynamic range; both are PS5 only.")
                        id: codecLocalPS5
                        Layout.preferredWidth: Math.round(400 * root.ui)
                        property bool openGlBackend: Chiaki.settings.rendererBackend === 1
						model: openGlBackend ? [qsTr("H264"), qsTr("H265 (Default)")] : [qsTr("H264"), qsTr("H265 (Default)"), qsTr("H265 HDR")]
                        currentIndex: Chiaki.settings.codecLocalPS5
                        onActivated: (index) => Chiaki.settings.codecLocalPS5 = index
                        visible: selectedConsole == SettingsDialog.Console.PS5
                        Keys.onReturnPressed: {
                            if (popup.visible) {
                                activated(highlightedIndex);
                                popup.close();
                            } else
                                popup.open();
                        }
                        KeyNavigation.up: bitrateLocalPS5
                        KeyNavigation.right: codecRemotePS5
                        KeyNavigation.down: codecLocalPS5
                        KeyNavigation.priority: {
                            if(!popup.visible)
                                KeyNavigation.BeforeItem
                            else
                                KeyNavigation.AfterItem
                        }
                    }

                        C.ComboBox {
                            help: qsTr("How the video is compressed. H265 looks better at the same bitrate and H265 HDR adds high dynamic range; both are PS5 only.")
                            id: codecRemotePS5
                            Layout.preferredWidth: Math.round(400 * root.ui)
                        property bool openGlBackend: Chiaki.settings.rendererBackend === 1
                        model: openGlBackend ? [qsTr("H264"), qsTr("H265 (Default)")] : [qsTr("H264"), qsTr("H265 (Default)"), qsTr("H265 HDR")]
                            currentIndex: Chiaki.settings.codecRemotePS5
                            onActivated: (index) => Chiaki.settings.codecRemotePS5 = index
                            visible: selectedConsole == SettingsDialog.Console.PS5
                            lastInFocusChain: true
                            Keys.onReturnPressed: {
                                if (popup.visible) {
                                    activated(highlightedIndex);
                                    popup.close();
                                } else
                                    popup.open();
                            }
                            KeyNavigation.up: bitrateRemotePS5
                            KeyNavigation.left: codecLocalPS5
                            KeyNavigation.priority: {
                                if(!popup.visible)
                                    KeyNavigation.BeforeItem
                                else
                                    KeyNavigation.AfterItem
                            }
                        }
                    }
                }
            }

            Item {
                // Audio and Wifi
                Flickable {
                    id: audiowifiFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, audiowifigrid.width)
                    contentHeight: audiowifigrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        id: audiowifiScrollbar
                        policy: ScrollBar.AlwaysOn
                        visible: audiowifiFlick.contentHeight > audiowifiFlick.height
                    }
                    GridLayout {
                        id: audiowifigrid
                        columns: 3
                        rowSpacing: 10
                        columnSpacing: 20
                        onVisibleChanged: if (visible) Chiaki.settings.refreshAudioDevices()

                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Output Device")
                        }

                        C.ComboBox {
                            help: qsTr("Where the game's sound plays. Auto follows the system's default output.")
                            id: audioOutDevice
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            popup.x: (width - popup.width) / 2
                            popup.width: Math.round(700 * root.ui)
                            popup.font.pixelSize: 16
                            firstInFocusChain: true
                            model: [qsTr("Auto")].concat(Chiaki.settings.availableAudioOutDevices)
                            currentIndex: Math.max(0, model.indexOf(Chiaki.settings.audioOutDevice))
                            onActivated: (index) => Chiaki.settings.audioOutDevice = index ? model[index] : ""
                            KeyNavigation.down: audioInDevice
                            KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Auto")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Input Device")
                        }

                        C.ComboBox {
                            help: qsTr("The microphone used for voice chat. Auto follows the system's default input.")
                            id: audioInDevice
                            Layout.preferredWidth: Math.round(400 * root.ui)
                            popup.x: (width - popup.width) / 2
                            popup.width: Math.round(700 * root.ui)
                            popup.font.pixelSize: 16
                            model: [qsTr("Auto")].concat(Chiaki.settings.availableAudioInDevices)
                            currentIndex: Math.max(0, model.indexOf(Chiaki.settings.audioInDevice))
                            onActivated: (index) => Chiaki.settings.audioInDevice = index ? model[index] : ""
                            KeyNavigation.up: audioOutDevice
                            KeyNavigation.down: audioBufferSizeSlider
                            KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: Auto")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Audio Buffer Size")
                        }

                        C.Slider {
                            help: qsTr("How much sound is held back before playing. Smaller lowers the delay; raise it if the audio crackles.")
                            id: audioBufferSizeSlider
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 1
                            to: 10
                            stepSize: 1
                            value: Chiaki.settings.audioBufferSize / 1920 ? (Chiaki.settings.audioBufferSize / 1920) : 5
                            onMoved: Chiaki.settings.audioBufferSize = value * 1920;
                            KeyNavigation.up: audioInDevice

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: {
                                    (parent.value * 10).toFixed(0) + qsTr(" ms")
                                }
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 50 ms")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Audio Volume")
                        }

                        C.Slider {
                            help: qsTr("Volume of the game's sound in Farplay, separate from the system volume.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 128
                            stepSize: 1
                            value: Chiaki.settings.audioVolume
                            onMoved: Chiaki.settings.audioVolume = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: {
                                    ((parent.value / 128.0) * 100).toFixed(0) + qsTr("% volume")
                                }
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 100%")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Start With Microphone On")
                        }

                        C.CheckBox {
                            help: qsTr("Starts every session with the microphone on. Otherwise you unmute it from the stream menu.")
                            checked: Chiaki.settings.startMicUnmuted
                            onToggled: Chiaki.settings.startMicUnmuted = checked
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Speech Processing")
                            visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                        }

                        C.CheckBox {
                            help: qsTr("Cleans up your microphone before it is sent: removes background noise and the echo of the game's sound.")
                            text: qsTr("Remove noise and echo from the microphone")
                            checked: Chiaki.settings.speechProcessing
                            onToggled: Chiaki.settings.speechProcessing = !Chiaki.settings.speechProcessing
                            visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                            visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Noise Suppression")
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        C.Slider {
                            help: qsTr("How strongly background noise is removed from the microphone. Higher removes more but can thin your voice.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 60
                            stepSize: 1
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                            value: Chiaki.settings.noiseSuppressLevel
                            onMoved: Chiaki.settings.noiseSuppressLevel = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("%1 dB").arg(parent.value)
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 6 dB")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Echo Suppression")
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        C.Slider {
                            help: qsTr("How strongly the game's sound is removed from the microphone when it comes out of speakers.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 60
                            stepSize: 1
                            value: Chiaki.settings.echoSuppressLevel
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                            onMoved: Chiaki.settings.echoSuppressLevel = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("%1 dB").arg(parent.value)
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 30 dB")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                            visible: if (typeof Chiaki.settings.speechProcessing !== "undefined") {Chiaki.settings.speechProcessing} else {false}
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Weak Connection Warning")
                        }

                        C.Slider {
                            help: qsTr("Warns you during play when at least this share of packets is being lost. Set to 0 to never warn.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 100
                            stepSize: 1
                            value: Chiaki.settings.wifiDroppedNotif
                            onMoved: Chiaki.settings.wifiDroppedNotif = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr(">= %1% dropped packets").arg(parent.value)
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 3%")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Highest Packet Loss Reported")
                        }

                        C.Slider {
                            help: qsTr("The most packet loss reported back to the console. A lower cap keeps the console from lowering quality too eagerly.")
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 100
                            stepSize: 1
                            value: Chiaki.settings.packetLossReportedMax
                            onMoved: Chiaki.settings.packetLossReportedMax = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: qsTr("%1% packet loss").arg(parent.value)
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 5%")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Request Fresh Frame After Errors")
                        }

                        C.CheckBox {
                            help: qsTr("Asks the console for a fresh full frame when a damaged one can't be repaired. Clears artifacts sooner, with a brief hitch.")
                            checked: Chiaki.settings.iDROnFECFailureEnabled
                            onToggled: Chiaki.settings.iDROnFECFailureEnabled = !Chiaki.settings.iDROnFECFailureEnabled
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Automatic Quality")
                        }

                        C.CheckBox {
                            help: qsTr("Measures the connection each time you connect and asks for a lower resolution and bitrate than your stream settings when it looks slow, or when earlier sessions with that console kept losing packets. Never asks for more than your settings.")
                            checked: Chiaki.settings.autoQualityEnabled
                            onToggled: Chiaki.settings.autoQualityEnabled = !Chiaki.settings.autoQualityEnabled
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Report Lasting Packet Loss In Full")
                        }

                        C.CheckBox {
                            help: qsTr("Lifts the cap above while packets keep getting lost for seconds, so the console lowers its bitrate to what the connection carries. Single bursts stay capped.")
                            checked: Chiaki.settings.packetLossAdaptiveEnabled
                            onToggled: Chiaki.settings.packetLossAdaptiveEnabled = !Chiaki.settings.packetLossAdaptiveEnabled
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Show Stream Stats While Playing")
                        }

                        C.CheckBox {
                            help: qsTr("Keeps bitrate, packet loss and dropped frames on screen while you play.")
                            lastInFocusChain: true
                            checked: Chiaki.settings.showStreamStats
                            onToggled: Chiaki.settings.showStreamStats = !Chiaki.settings.showStreamStats
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }
                    }
                }
            }

            Item {
                // Consoles
                Flickable {
                    id: consolesFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, consolesLayout.width)
                    contentHeight: consolesLayout.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: consolesFlick.contentHeight > consolesFlick.height
                    }
                    ColumnLayout {
                        id: consolesLayout
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        spacing: Math.round(14 * root.ui)

                        C.Button {
                            help: qsTr("Pair a console with Farplay by its address and the 8-digit code from its Remote Play settings.")
                            id: registerNewButton
                            Layout.alignment: Qt.AlignLeft
                            Layout.topMargin: 10
                            leftPadding: 30
                            rightPadding: 30
                            firstInFocusChain: true
                            text: qsTr("Register a Console")
                            onClicked: root.showRegistDialog("255.255.255.255", true)
                            Material.roundedScale: root.corner
                        }

                        Label {
                            id: consolesLabel
                            Layout.alignment: Qt.AlignLeft
                            Layout.topMargin: Math.round(14 * root.ui)
                            text: qsTr("Registered Consoles")
                            font.bold: true
                            font.pixelSize: Math.round(19 * root.ui)
                        }

                        Label {
                            visible: Chiaki.settings.registeredHosts.length === 0
                            text: qsTr("None yet. Register one here, or choose a console on the main screen and connect.")
                            color: theme.muted
                            font.pixelSize: Math.round(15 * root.ui)
                        }

                        ListView {
                            id: consolesView
                            Layout.alignment: Qt.AlignLeft
                            Layout.preferredHeight: Math.min(count, 3) * Math.round(88 * root.ui)
                            onCountChanged: {
                                consolesView.contentHeight = consolesView.count * Math.round(88 * root.ui) + consolesView.anchors.topMargin;
                            }
                            keyNavigationEnabled: false
                            width: Math.round(760 * root.ui)
                            ScrollBar.vertical: C.ScrollBar {
                                id: consolesScrollbar
                                policy: ScrollBar.AlwaysOn
                                visible: consolesView.contentHeight > consolesView.height
                            }
                            clip: true
                            model: Chiaki.settings.registeredHosts
                            delegate: ItemDelegate {
                                height: Math.round(88 * root.ui)
                                width: ListView.view ? ListView.view.width : 0
                                hoverEnabled: false

                                // A card per console: who it is on the left, what you can do on the right.
                                background: Rectangle {
                                    anchors {
                                        fill: parent
                                        topMargin: Math.round(5 * root.ui)
                                        bottomMargin: Math.round(5 * root.ui)
                                    }
                                    radius: root.corner
                                    color: Qt.alpha(theme.foreground, 0.06)
                                    border.color: theme.border
                                }
                                contentItem: Item {}

                                Column {
                                    anchors {
                                        left: parent.left
                                        leftMargin: Math.round(24 * root.ui)
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: Math.round(3 * root.ui)

                                    Label {
                                        text: modelData.name
                                        font.bold: true
                                        font.pixelSize: Math.round(18 * root.ui)
                                    }

                                    Label {
                                        text: (modelData.ps5 ? "PlayStation 5" : "PlayStation 4") + "  ·  " + (Chiaki.settings.streamerMode ? qsTr("ID hidden") : modelData.mac)
                                        color: theme.muted
                                        font.pixelSize: Math.round(14 * root.ui)
                                    }
                                }

                                CheckBox {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: false
                                    property bool lastDownInFocusChain: index > consolesView.count + hiddenConsolesView.count - 2

                                    id: autoConnectButton
                                    anchors {
                                        right: deleteConsoleButton.left
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: Math.round(24 * root.ui)
                                    }
                                    text: qsTr("Connect on start")
                                    font.pixelSize: Math.round(15 * root.ui)
                                    spacing: Math.round(10 * root.ui)
                                    indicator: C.SwitchIndicator { control: autoConnectButton }

                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                        case Qt.Key_Right:
                                            if (!lastInFocusChain) {
                                                let item = nextItemInFocusChain();
                                                if (item)
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Up:
                                            if (!firstInFocusChain) {
                                                let item = nextItemInFocusChain(false);
                                                if (item) {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    dialog.ensureItemVisibleInFlick(consolesView, item);
                                                }
                                                let count = index > 0 ? 2: 0;
                                                for(var i = 0; i < count; i++)
                                                {
                                                    let item2 = item.nextItemInFocusChain(false);
                                                    if (item)
                                                    {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                        item = item2;
                                                    }
                                                }
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Down:
                                            if (!lastDownInFocusChain) {
                                                let item = nextItemInFocusChain();
                                                if (item) {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    dialog.ensureItemVisibleInFlick(consolesView, item);
                                                }
                                                let count = 2;
                                                for(var i = 0; i < count; i++)
                                                {
                                                    let item2 = item.nextItemInFocusChain();
                                                    if (item)
                                                    {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                        item = item2;
                                                    }
                                                }
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Return:
                                            if (visualFocus) {
                                                toggle();
                                                toggled();
                                            }
                                            event.accepted = true;
                                            break;
                                        }
                                    }
                                }

                                C.PlainPill {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: index > consolesView.count + hiddenConsolesView.count - 2

                                    Component.onDestruction: {
                                        if (visualFocus) {
                                            let item = nextItemInFocusChain();
                                            if (item)
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                        }
                                    }
                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                            case Qt.Key_Left:
                                                if (!firstInFocusChain) {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item)
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Up:
                                                if (!firstInFocusChain)
                                                {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                    }
                                                    let count = 2;
                                                    for(var i = 0; i < count; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain(false);
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            dialog.ensureItemVisibleInFlick(consolesView, item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Down:
                                                if (!lastInFocusChain) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(consolesView, item);
                                                    }
                                                    let count = index < consolesView.count - 1 ? 2: 0;
                                                    for(var i = 0; i < count; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain();
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            dialog.ensureItemVisibleInFlick(consolesView, item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Return:
                                                if (visualFocus) {
                                                    clicked();
                                                }
                                                event.accepted = true;
                                                break;
                                        }
                                    }
                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: Math.round(22 * root.ui)
                                    }
                                    id: deleteConsoleButton
                                    danger: true
                                    text: qsTr("Delete")
                                    onClicked: root.showConfirmDialog(qsTr("Delete Console"), qsTr("Remove this console's registration?\nYou would have to register it again to connect."), () => Chiaki.settings.deleteRegisteredHost(index));
                                }
                            }
                        }

                        Label {
                            id: hiddenConsolesLabel
                            Layout.alignment: Qt.AlignLeft
                            Layout.topMargin: Math.round(14 * root.ui)
                            text: qsTr("Hidden Consoles")
                            font.bold: true
                            font.pixelSize: Math.round(19 * root.ui)
                        }
                        Label {
                            visible: Chiaki.hiddenHosts.length === 0
                            text: qsTr("None. Consoles you hide on the main screen are listed here, to bring back.")
                            color: theme.muted
                            font.pixelSize: Math.round(15 * root.ui)
                        }

                        ListView {
                            id: hiddenConsolesView
                            Layout.alignment: Qt.AlignLeft
                            keyNavigationEnabled: false
                            Layout.preferredHeight: Math.min(count, 3) * Math.round(88 * root.ui)
                            onCountChanged: {
                                hiddenConsolesView.contentHeight = hiddenConsolesView.count * Math.round(88 * root.ui) + hiddenConsolesView.anchors.topMargin;
                            }
                            clip: true
                            width: Math.round(760 * root.ui)
                            ScrollBar.vertical: C.ScrollBar {
                                id: hiddenConsolesScrollbar
                                policy: ScrollBar.AlwaysOn
                                visible: hiddenConsolesView.contentHeight > hiddenConsolesView.height
                            }
                            model: Chiaki.hiddenHosts
                            delegate: ItemDelegate {
                                height: Math.round(88 * root.ui)
                                width: ListView.view ? ListView.view.width : 0
                                hoverEnabled: false

                                // A card per console: who it is on the left, what you can do on the right.
                                background: Rectangle {
                                    anchors {
                                        fill: parent
                                        topMargin: Math.round(5 * root.ui)
                                        bottomMargin: Math.round(5 * root.ui)
                                    }
                                    radius: root.corner
                                    color: Qt.alpha(theme.foreground, 0.06)
                                    border.color: theme.border
                                }
                                contentItem: Item {}

                                Column {
                                    anchors {
                                        left: parent.left
                                        leftMargin: Math.round(24 * root.ui)
                                        verticalCenter: parent.verticalCenter
                                    }
                                    spacing: Math.round(3 * root.ui)

                                    Label {
                                        text: modelData.name
                                        font.bold: true
                                        font.pixelSize: Math.round(18 * root.ui)
                                    }

                                    Label {
                                        text: Chiaki.settings.streamerMode ? qsTr("ID hidden") : modelData.mac
                                        color: theme.muted
                                        font.pixelSize: Math.round(14 * root.ui)
                                    }
                                }

                                C.PlainPill {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: index > hiddenConsolesView.count - 2

                                    Component.onDestruction: {
                                        if (visualFocus) {
                                            let item = nextItemInFocusChain();
                                            if (item)
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                        }
                                    }
                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                            case Qt.Key_Up:
                                                if (!firstInFocusChain)
                                                {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(hiddenConsolesView, item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Down:
                                                if (!lastInFocusChain) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        dialog.ensureItemVisibleInFlick(hiddenConsolesView, item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Return:
                                                if (visualFocus) {
                                                    clicked();
                                                }
                                                event.accepted = true;
                                                break;
                                        }
                                    }
                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: Math.round(22 * root.ui)
                                    }
                                    text: qsTr("Show Again")
                                    onClicked: root.showConfirmDialog(qsTr("Show Console"), qsTr("Show this console on the main screen again?"), () => Chiaki.unhideHost(modelData.mac));
                                }
                            }
                        }
                    }
                }
            }

            Item {
                // Keys
                id: controllerMapping
                Flickable {
                    id: keysFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, keysGrid.width)
                    contentHeight: keysGrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    function ensureItemVisible(item) {
                        if (!item)
                            return;
                        const top = item.mapToItem(keysGrid, 0, 0).y;
                        const bottom = top + item.height;
                        if (top < contentY)
                            contentY = top;
                        else if (bottom > contentY + height)
                            contentY = bottom - height;
                    }
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: keysFlick.contentHeight > keysFlick.height
                    }
                    GridLayout {
                        id: keysGrid
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        columns: 3
                        rowSpacing: Math.round(8 * root.ui)
                        columnSpacing: Math.round(28 * root.ui)

                        C.PlainPill {
                            id: resetAllKeys
                            text: qsTr("Reset All Keys")
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            property bool firstInFocusChain: true
                            property bool lastInFocusChain: false
                            onClicked: Chiaki.settings.clearKeyMapping()
                            onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                            Component.onDestruction: {
                                if (visualFocus) {
                                    let item = nextItemInFocusChain();
                                    if (item)
                                        item.forceActiveFocus(Qt.TabFocusReason);
                                }
                            }
                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                case Qt.Key_Down:
                                    if (!lastInFocusChain) {
                                        let item = nextItemInFocusChain();
                                        if (item) {
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                            keysFlick.ensureItemVisible(item);
                                        }
                                        for(var i = 0; i < 3; i++)
                                        {
                                            let item2 = item.nextItemInFocusChain();
                                            if (item)
                                            {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                                item = item2;
                                            }
                                        }
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Right:
                                    if (!lastInFocusChain) {
                                        let item = nextItemInFocusChain();
                                        if (item) {
                                            item.forceActiveFocus(Qt.TabFocusReason);
                                            keysFlick.ensureItemVisible(item);
                                        }
                                        event.accepted = true;
                                    }
                                    break;
                                case Qt.Key_Return:
                                    if (visualFocus) {
                                        clicked();
                                    }
                                    event.accepted = true;
                                    break;
                                }
                            }
                        }

                        CheckBox {
                            id: keyboardSwitch
                            text: qsTr("Use the keyboard as a controller")
                            spacing: Math.round(10 * root.ui)
                            indicator: C.SwitchIndicator { control: keyboardSwitch }
                            checked: {
                                Chiaki.settings.keyboardEnabled
                            }
                            onToggled: Chiaki.settings.keyboardEnabled = checked
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            property bool firstInFocusChain: false
                            property bool lastInFocusChain: false
                            onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                            Component.onDestruction: {
                                if (visualFocus) {
                                    let item = nextItemInFocusChain();
                                    if (item)
                                        item.forceActiveFocus(Qt.TabFocusReason);
                                }
                            }
                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                    case Qt.Key_Left:
                                        if (!firstInFocusChain) {
                                            let item = nextItemInFocusChain(false);
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Right:
                                        if  (!lastInFocusChain) {
                                            let item = nextItemInFocusChain();
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Down:
                                        if (!lastInFocusChain) {
                                            let item = nextItemInFocusChain();
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            for(var i = 0; i < 3; i++)
                                            {
                                                let item2 = item.nextItemInFocusChain();
                                                if (item)
                                                {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    keysFlick.ensureItemVisible(item);
                                                    item = item2;
                                                }
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Return:
                                        if (visualFocus) {
                                            toggle();
                                            toggled();
                                        }
                                        event.accepted = true;
                                        break;
                                }
                            }
                        }
                        CheckBox {
                            id: mouseSwitch
                            text: qsTr("Use the mouse as the touchpad")
                            spacing: Math.round(10 * root.ui)
                            indicator: C.SwitchIndicator { control: mouseSwitch }
                            checked: {
                                Chiaki.settings.mouseTouchEnabled
                            }
                            onToggled: Chiaki.settings.mouseTouchEnabled = checked
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            property bool firstInFocusChain: false
                            property bool lastInFocusChain: false
                            onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                            Component.onDestruction: {
                                if (visualFocus) {
                                    let item = nextItemInFocusChain();
                                    if (item)
                                        item.forceActiveFocus(Qt.TabFocusReason);
                                }
                            }
                            Keys.onPressed: (event) => {
                                switch (event.key) {
                                    case Qt.Key_Left:
                                        if (!firstInFocusChain) {
                                            let item = nextItemInFocusChain(false);
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Down:
                                        if (!lastInFocusChain) {
                                            let item = nextItemInFocusChain();
                                            if (item) {
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                keysFlick.ensureItemVisible(item);
                                            }
                                            for(var i = 0; i < 3; i++)
                                            {
                                                let item2 = item.nextItemInFocusChain();
                                                if (item)
                                                {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    keysFlick.ensureItemVisible(item);
                                                    item = item2;
                                                }
                                            }
                                            event.accepted = true;
                                        }
                                        break;
                                    case Qt.Key_Return:
                                        if (visualFocus) {
                                            toggle();
                                            toggled();
                                        }
                                        event.accepted = true;
                                        break;
                                }
                            }
                        }
                        Repeater {
                            id: chiakiKeys
                            model: Chiaki.settings.controllerMapping

                            RowLayout {
                                spacing: Math.round(16 * root.ui)

                                // The controller button, drawn rather than named.
                                Item {
                                    Layout.preferredWidth: Math.round(70 * root.ui)
                                    Layout.preferredHeight: padIcon.implicitHeight

                                    C.PadIcon {
                                        id: padIcon
                                        anchors {
                                            right: parent.right
                                            verticalCenter: parent.verticalCenter
                                        }
                                        name: modelData.buttonName
                                    }
                                }

                                C.PlainPill {
                                    property bool firstInFocusChain: false
                                    property bool lastInFocusChain: index == (chiakiKeys.count - 1)
                                    Layout.preferredWidth: Math.round(170 * root.ui)
                                    text: modelData.keyName
                                    onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)
                                    Component.onDestruction: {
                                        if (visualFocus) {
                                            let item = nextItemInFocusChain();
                                            if (item)
                                                item.forceActiveFocus(Qt.TabFocusReason);
                                        }
                                    }
                                    onClicked: {
                                        keyDialog.show({
                                            value: modelData.buttonValue,
                                            mappingIndex: index,
                                            callback: (name) => text = name,
                                        });
                                    }
                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                            case Qt.Key_Left:
                                                if (!firstInFocusChain && ((index % 3) != 0)) {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Right:
                                                if  (!lastInFocusChain && (index % 3) != 2) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Up:
                                                if (!firstInFocusChain)
                                                {
                                                    let item = nextItemInFocusChain(false);
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    for(var i = 0; i < 3; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain(false);
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Down:
                                                if (!lastInFocusChain && index < (chiakiKeys.count - 3)) {
                                                    let item = nextItemInFocusChain();
                                                    if (item) {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                    }
                                                    for(var i = 0; i < 3; i++)
                                                    {
                                                        let item2 = item.nextItemInFocusChain();
                                                        if (item)
                                                        {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                            item = item2;
                                                        }
                                                    }
                                                    event.accepted = true;
                                                }
                                                break;
                                            case Qt.Key_Return:
                                                if (visualFocus) {
                                                    clicked();
                                                }
                                                break;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                // Controllers
                Flickable {
                    id: controllersFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, controllersLayout.width)
                    contentHeight: controllersLayout.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        id: controllersScrollbar
                        policy: ScrollBar.AlwaysOn
                        visible: controllersFlick.contentHeight > controllersFlick.height
                    }
                    ColumnLayout {
                        id: controllersLayout
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                        }
                        spacing: Math.round(12 * root.ui)
                        C.Button {
                            help: qsTr("Remap the buttons of a connected controller. Press a button on it to choose which one.")
                            Layout.alignment: Qt.AlignLeft
                            id: controllerMappingChange
                            firstInFocusChain: true
                            text: qsTr("Change Controller Mapping")
                            onClicked: controllerMappingDialog.show({
                                reset: false
                            });
                        }
                        C.Button {
                            help: qsTr("Puts a controller's buttons back to their defaults. Press a button on it to choose which one.")
                            Layout.alignment: Qt.AlignLeft
                            id: controllerMappingReset
                            text: qsTr("Reset Controller Mapping")
                            onClicked: controllerMappingDialog.show({
                                reset: true
                            });
                        }

                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Controller in Background")
                            }
                            C.CheckBox {
                                help: qsTr("Keeps sending controller input to the console while another window has the focus.")
                                id: backgroundController
                                text: qsTr("Keep sending input when another window has focus")
                                checked: {
                                    Chiaki.settings.allowJoystickBackgroundEvents
                                }
                                onToggled: Chiaki.settings.allowJoystickBackgroundEvents = checked
                            }

                            Label {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: on")
                                color: theme.muted
                                font.pixelSize: Math.round(14 * root.ui)
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("D-pad Touchpad Emulation")
                            }
                            C.CheckBox {
                                help: qsTr("Lets controllers without a touchpad send touches and swipes with the D-pad, after the switch combo below.")
                                id: dpadTouch
                                checked: Chiaki.settings.dpadTouchEnabled
                                onToggled: Chiaki.settings.dpadTouchEnabled = !Chiaki.settings.dpadTouchEnabled
                                KeyNavigation.priority: KeyNavigation.BeforeItem
                                KeyNavigation.up: backgroundController
                                KeyNavigation.left: dpadTouch
                                KeyNavigation.right: dpadTouch
                                KeyNavigation.down: {
                                    if(touchIncrement.visible)
                                        touchIncrement
                                    else
                                        posButtons
                                }
                            }

                            Label {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: on")
                                color: theme.muted
                                font.pixelSize: Math.round(14 * root.ui)
                            }
                        }

                        RowLayout {
                            id: touchIncrementLayout
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            visible: Chiaki.settings.dpadTouchEnabled
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("D-pad Touch Step")
                            }

                            C.Slider {
                                help: qsTr("How far each D-pad press moves the emulated touch. Larger values swipe faster.")
                                id: touchIncrement
                                Layout.preferredWidth: Math.round(250 * root.ui)
                                from: 1
                                to: 1079
                                stepSize: 1
                                value: Chiaki.settings.dpadTouchIncrement
                                onMoved: Chiaki.settings.dpadTouchIncrement = value

                                Label {
                                    anchors {
                                        left: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 10
                                    }
                                    text: qsTr("%1 mm").arg(parent.value / 100)
                                }
                                KeyNavigation.priority: KeyNavigation.BeforeItem
                                KeyNavigation.up: dpadTouch
                                KeyNavigation.down: {
                                    if(dpadShortcut1.visible)
                                        dpadShortcut1
                                    else
                                        posButtons;
                                }
                            }

                            Label {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                Layout.leftMargin: 100
                                text: qsTr("Default: 0.3 mm")
                                color: theme.muted
                                font.pixelSize: Math.round(14 * root.ui)
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            visible: Chiaki.settings.dpadTouchEnabled
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("D-pad Switch Buttons")
                            }

                            C.ComboBox {
                                help: qsTr("The buttons to press together to switch the D-pad between normal use and touchpad emulation.")
                                id: dpadShortcut1
                                Layout.preferredWidth: Math.round(148 * root.ui)
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut1
                                onActivated: index => Chiaki.settings.dpadTouchShortcut1 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut1
                                KeyNavigation.right: dpadShortcut2
                            }

                            C.ComboBox {
                                help: qsTr("The buttons to press together to switch the D-pad between normal use and touchpad emulation.")
                                id: dpadShortcut2
                                Layout.preferredWidth: Math.round(148 * root.ui)
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut2
                                onActivated: index => Chiaki.settings.dpadTouchShortcut2 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut1
                                KeyNavigation.right: dpadShortcut3
                            }

                            C.ComboBox {
                                help: qsTr("The buttons to press together to switch the D-pad between normal use and touchpad emulation.")
                                id: dpadShortcut3
                                Layout.preferredWidth: Math.round(148 * root.ui)
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut3
                                onActivated: index => Chiaki.settings.dpadTouchShortcut3 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut2
                                KeyNavigation.right: dpadShortcut4
                            }

                            C.ComboBox {
                                help: qsTr("The buttons to press together to switch the D-pad between normal use and touchpad emulation.")
                                id: dpadShortcut4
                                Layout.preferredWidth: Math.round(148 * root.ui)
                                implicitContentWidthPolicy: ComboBox.WidestText
                                firstInFocusChain: false
                                model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Circle"), qsTr("Square"), qsTr("Triangle"), qsTr("D-pad Left"), qsTr("D-pad Right"), qsTr("D-pad Up"), qsTr("D-pad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                currentIndex: Chiaki.settings.dpadTouchShortcut4
                                onActivated: index => Chiaki.settings.dpadTouchShortcut4 = index
                                KeyNavigation.priority: {
                                    if(!popup.visible)
                                        KeyNavigation.BeforeItem
                                    else
                                        KeyNavigation.AfterItem
                                }
                                KeyNavigation.up: touchIncrement
                                KeyNavigation.down: posButtons
                                KeyNavigation.left: dpadShortcut3
                                KeyNavigation.right: dpadShortcut4
                            }

                            Label {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: L1 + R1 + D-pad Up")
                                color: theme.muted
                                font.pixelSize: Math.round(14 * root.ui)
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Buttons By Position")
                            }

                            C.CheckBox {
                                help: qsTr("Maps face buttons by where they sit rather than by their letter, so a Nintendo-layout controller matches the PlayStation layout.")
                                id: posButtons
                                text: qsTr("Match buttons by where they sit, not their letter")
                                checked: Chiaki.settings.buttonsByPosition
                                onToggled: Chiaki.settings.buttonsByPosition = checked
                                KeyNavigation.priority: KeyNavigation.BeforeItem
                                KeyNavigation.up: {
                                    if(dpadShortcut1.visible)
                                        dpadShortcut1
                                    else
                                        dpadTouch;
                                }
                                KeyNavigation.down: rumbleHaptics
                                KeyNavigation.left: posButtons
                                KeyNavigation.right: posButtons
                            }

                            Label {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: off")
                                color: theme.muted
                                font.pixelSize: Math.round(14 * root.ui)
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Rumble Haptics")
                            }

                            C.ComboBox {
                                help: qsTr("Strength of rumble on controllers without DualSense haptics.")
                                id: rumbleHaptics
                                Layout.preferredWidth: Math.round(400 * root.ui)
                                model: [qsTr("Off"), qsTr("Very Weak"), qsTr("Weak"), qsTr("Normal"), qsTr("Strong"), qsTr("Very Strong")]
                                currentIndex: Chiaki.settings.rumbleHapticsIntensity
                                onActivated: (index) => Chiaki.settings.rumbleHapticsIntensity = index;
                            }

                            Label {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("Default: Normal")
                                color: theme.muted
                                font.pixelSize: Math.round(14 * root.ui)
                            }
                        }
                        RowLayout {
                            spacing: Math.round(16 * root.ui)
                            Layout.alignment: Qt.AlignLeft
                            Label {
                                Layout.preferredWidth: dialog.labelColumn
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                text: qsTr("True Haptics Intensity")
                            }

                            C.Slider {
                                help: qsTr("Strength of the DualSense's detailed haptics. Leave it at the start to use the console's own setting.")
                                id: hapticOverride
                                Layout.preferredWidth: Math.round(250 * root.ui)
                                from: 0
                                to: 2
                                stepSize: 0.1
                                value: Chiaki.settings.hapticOverride
                                onMoved: Chiaki.settings.hapticOverride = value;
                                lastInFocusChain: true
                                Label {
                                    anchors {
                                        left: parent.right
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 10
                                    }
                                    text: {
                                        if(parent.value > 0.99 && parent.value < 1.01)
                                            qsTr("console setting")
                                        else
                                            (parent.value * 100).toFixed(0) + qsTr(" % console setting")
                                    }
                                }
                            }

                            Label {
                                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                Layout.leftMargin: 250
                                text: qsTr("Default: the console's own setting")
                                color: theme.muted
                                font.pixelSize: Math.round(14 * root.ui)
                            }
                        }
                    }
                }
            }

            Item {
                // Remote (PSN and Hole Punching)
                Flickable {
                    id: remoteFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, remoteGrid.width)
                    contentHeight: remoteGrid.y + remoteGrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: remoteFlick.contentHeight > remoteFlick.height
                    }
                    GridLayout {
                        id: remoteGrid
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                            topMargin: 30
                        }
                        columns: 3
                        rowSpacing: 20
                        columnSpacing: 10

                        // Who is signed in, or that nobody is.
                        RowLayout {
                            Layout.columnSpan: 3
                            Layout.bottomMargin: Math.round(8 * root.ui)
                            spacing: Math.round(14 * root.ui)

                            C.Avatar {
                                implicitWidth: Math.round(76 * root.ui)
                                source: resetPsnTokens.visible && !Chiaki.settings.streamerMode ? Chiaki.settings.psnAvatarUrl : ""
                                name: resetPsnTokens.visible && !Chiaki.settings.streamerMode ? Chiaki.settings.psnOnlineId : ""
                            }

                            ColumnLayout {
                                spacing: Math.round(2 * root.ui)

                                Label {
                                    text: !resetPsnTokens.visible ? qsTr("Not signed in")
                                        : Chiaki.settings.streamerMode ? qsTr("Signed in")
                                        : Chiaki.settings.psnOnlineId ? Chiaki.settings.psnOnlineId
                                        : qsTr("Signed in")
                                    font.pixelSize: Math.round(22 * root.ui)
                                    font.bold: true
                                }

                                Label {
                                    text: resetPsnTokens.visible
                                        ? qsTr("Signed in to PlayStation Network. Your consoles register without a code: choose one on the main screen and connect.")
                                        : qsTr("Sign in to register consoles without a code and to play away from home.")
                                    color: theme.muted
                                    font.pixelSize: Math.round(14 * root.ui)
                                }
                            }
                        }

                        C.Button {
                            help: qsTr("Sign in to PlayStation Network to register consoles without a code and to play away from home without port forwarding.")
                            id: openPsnLogin
                            firstInFocusChain: visible
                            Layout.alignment: Qt.AlignLeft
                            Layout.columnSpan: 3

                            text: qsTr("Sign in to PSN")
                            onClicked: {
                                root.showPSNTokenDialog(false)
                            }
                            Material.roundedScale: root.corner
                            visible: !Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId
                        }

                        C.Button {
                            help: qsTr("Signs Farplay out of PlayStation Network. Consoles you registered stay registered.")
                            id: resetPsnTokens
                            leftPadding: 30
                            rightPadding: 30
                            text: qsTr("Sign out of PSN")
                            firstInFocusChain: !openPsnLogin.visible
                            Layout.alignment: Qt.AlignLeft
                            Layout.columnSpan: 3
                            onClicked: {
                                Chiaki.settings.psnRefreshToken = ""
                                Chiaki.settings.psnAuthToken = ""
                                Chiaki.settings.psnAuthTokenExpiry = ""
                                Chiaki.settings.psnAccountId = ""
                                openPsnLogin.forceActiveFocus(Qt.TabFocusReason);
                            }
                            Material.roundedScale: root.corner
                            visible: Chiaki.settings.psnRefreshToken && Chiaki.settings.psnAuthToken && Chiaki.settings.psnAuthTokenExpiry && Chiaki.settings.psnAccountId
                        }


                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Port Guessing")
                        }

                        C.CheckBox {
                            help: qsTr("Always guesses ports when connecting over the internet, instead of only when the router seems to need it. Try it if remote connections fail.")
                            id: holePunchGuessingCheckbox
                            text: qsTr("Always guess ports for remote connections")
                            checked: Chiaki.settings.portGuessingEnabled
                            onToggled: Chiaki.settings.portGuessingEnabled = checked
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: off")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Ports to Try")
                        }

                        C.Slider {
                            help: qsTr("How many ports are tried when guessing. More tries connect through stricter routers but take longer.")
                            id: portGuessCountSlider
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 75
                            stepSize: 1
                            value: Chiaki.settings.portGuessCount
                            onMoved: Chiaki.settings.portGuessCount = value

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: parent.value + qsTr(" guesses")
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 75")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Connections at Once")
                        }

                        C.Slider {
                            help: qsTr("How many connections are opened at once while guessing ports. Lower it if your router struggles.")
                            id: portGuessSocketSlider
                            Layout.preferredWidth: Math.round(250 * root.ui)
                            from: 0
                            to: 500
                            stepSize: 1
                            value: Chiaki.settings.portGuessSocketCount
                            onMoved: Chiaki.settings.portGuessSocketCount = value
                            lastInFocusChain: true

                            Label {
                                anchors {
                                    left: parent.right
                                    verticalCenter: parent.verticalCenter
                                    leftMargin: 10
                                }
                                text: parent.value + qsTr(" sockets")
                            }
                        }

                        Label {
                            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                            text: qsTr("Default: 250")
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }
                    }
                }
            }

            Item {
                // Config (Options such as Import/Export and Logging)
                Flickable {
                    id: configFlick
                    anchors {
                        fill: parent
                        topMargin: 20
                        bottomMargin: 20
                    }
                    clip: true
                    contentWidth: Math.max(width, configGrid.width)
                    contentHeight: configGrid.y + configGrid.height
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: C.ScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: configFlick.contentHeight > configFlick.height
                    }
                    GridLayout {
                        id: configGrid
                        anchors {
                            top: parent.top
                            left: parent.left
                            leftMargin: Math.round(40 * root.ui)
                            topMargin: 30
                        }
                        columns: 1
                        rowSpacing: 20
                        columnSpacing: 10

                        Label {
                            text: {
                                if(Chiaki.settings.currentProfile)
                                    qsTr("Current Profile: ") + Chiaki.settings.currentProfile
                                else
                                    qsTr("Current Profile: default")
                            }
                        }

                        C.Button {
                            help: qsTr("Profiles keep separate settings and consoles, for example one per person. Create, switch or delete them here.")
                            id: profile
                            firstInFocusChain: true
                            text: qsTr("Manage Profiles")
                            onClicked: {
                                root.showProfileDialog()
                            }
                            Material.roundedScale: root.corner
                        }

                    C.Button {
                        help: qsTr("Saves all settings and registered consoles to a file, to move them to another computer or keep a backup.")
                        id: exportButton
                        text: qsTr("Export Settings…")
                        onClicked: {
                            Chiaki.settings.exportSettings();
                        }
                        Material.roundedScale: root.corner
                    }

                    C.Button {
                        help: qsTr("Replaces the current settings with those from an exported file.")
                        id: importButton
                        text: qsTr("Import Settings…")
                        onClicked: {
                            Chiaki.settings.importSettings();
                        }
                        Material.roundedScale: root.corner
                    }

                    C.Button {
                        help: qsTr("Version, authors and license.")
                        id: aboutButton
                        text: qsTr("About Farplay")
                        onClicked: aboutDialog.open()
                        Material.roundedScale: root.corner
                    }

                    C.CheckBox {
                        help: qsTr("Leaves addresses and account details out of the log files, so they are safe to share. On by default.")
                        text: qsTr("Keep personal details out of logs")
                        checked: Chiaki.settings.logSanitize
                        onToggled: Chiaki.settings.logSanitize = checked
                    }

                        C.CheckBox {
                            help: qsTr("Writes far more detail to the log files. Turn it on only while tracking down a problem; it costs performance.")
                            text: qsTr("Verbose logging")
                            checked: Chiaki.settings.logVerbose
                            lastInFocusChain: true
                            onToggled: Chiaki.settings.logVerbose = checked
                        }
                    }
                }
            }
        }

        Connections {
            target: dialog.Window.window
            function onActiveFocusItemChanged() {
                dialog.ensureActiveFocusVisible()
            }
        }

        Item {
            Timer {
                id: openTimer
                interval: 100
                running: false
                onTriggered: {
                    if(controllerMappingDialog.resetMapping)
                    {
                        if(!Chiaki.controllerMappingDefaultMapping)
                        {
                            quitControllerMapping = false;
                            Chiaki.controllerMappingReset();
                        }
                        controllerMappingDialog.close();
                    }
                    else
                    {
                        controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                        root.showControllerMappingDialog();
                        quitControllerMapping = false;
                        controllerMappingDialog.resetFocus = false;
                        controllerMappingDialog.close();
                    }
                }
            }
        }

        Dialog {
            id: aboutDialog
            parent: Overlay.overlay
            // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
            Material.theme: theme.light ? Material.Light : Material.Dark
            Material.accent: theme.accent
            Material.background: theme.surface
            Material.foreground: theme.foreground
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            // The overlay has no size of its own here, so the dim takes the root's.
            Overlay.modal: Item {
                Rectangle {
                    width: root.width
                    height: root.height
                    color: Qt.alpha("black", theme.light ? 0.3 : 0.55)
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
            modal: true
            padding: Math.round(36 * root.ui)
            onAboutToHide: aboutButton.forceActiveFocus(Qt.TabFocusReason)

            background: Rectangle {
                radius: root.corner * 1.5
                color: theme.surface
                border.color: theme.border
            }

            ColumnLayout {
                spacing: Math.round(22 * root.ui)
                onVisibleChanged: if (visible) forceActiveFocus(Qt.TabFocusReason)
                Keys.onReturnPressed: aboutDialog.close()
                Keys.onEscapePressed: aboutDialog.close()

                RowLayout {
                    spacing: Math.round(26 * root.ui)

                    Image {
                        readonly property int side: Math.round(132 * root.ui)
                        Layout.preferredWidth: side
                        Layout.preferredHeight: side
                        sourceSize: Qt.size(side * 2, side * 2)
                        source: "qrc:/icons/farplay.svg"
                    }

                    ColumnLayout {
                        spacing: Math.round(4 * root.ui)

                        Label {
                            text: "Farplay"
                            font.pixelSize: Math.round(40 * root.ui)
                            font.bold: true
                        }

                        Label {
                            text: qsTr("Play your PlayStation from another screen")
                            color: theme.muted
                            font.pixelSize: Math.round(16 * root.ui)
                        }

                        Label {
                            Layout.topMargin: Math.round(6 * root.ui)
                            text: qsTr("Version %1").arg(Qt.application.version)
                            color: theme.muted
                            font.pixelSize: Math.round(14 * root.ui)
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: theme.border
                }

                Label {
                    Layout.preferredWidth: Math.round(560 * root.ui)
                    wrapMode: Text.Wrap
                    textFormat: Text.StyledText
                    font.pixelSize: Math.round(15 * root.ui)
                    text: qsTr("Farplay is built on <b>chiaki-ng</b> by Street Pea, which continues <b>Chiaki</b> by Florian Märkl. The connection, streaming and controller support are their work; Farplay adds its own interface, discovery and network handling on top.")
                }

                Label {
                    Layout.preferredWidth: Math.round(560 * root.ui)
                    wrapMode: Text.Wrap
                    color: theme.muted
                    font.pixelSize: Math.round(13 * root.ui)
                    text: qsTr("Free software under the GNU Affero General Public License, version 3: you may use, change and share it, and anyone you share it with must get the source under the same terms. It comes without any warranty. Farplay is not affiliated with or endorsed by Sony Interactive Entertainment; PlayStation is their trademark.")
                }

                C.ActionButton {
                    Layout.alignment: Qt.AlignRight
                    text: qsTr("Close")
                    glyph: "cross"
                    key: "Enter"
                    primary: true
                    onClicked: aboutDialog.close()
                }
            }
        }

        Dialog {
            id: keyDialog
            focus: false
            property int buttonValue
            property var buttonCallback
            property var keysIndex
            parent: Overlay.overlay
            // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
            Material.theme: theme.light ? Material.Light : Material.Dark
            Material.accent: theme.accent
            Material.background: theme.surface
            Material.foreground: theme.foreground
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("Key Capture")
            modal: true
            standardButtons: Dialog.Close
            closePolicy: Popup.CloseOnPressOutside
            onOpened: keyLabel.forceActiveFocus(Qt.TabFocusReason)
            onClosed: {
                let item = chiakiKeys.itemAt(keysIndex)
                if(item)
                {
                    let item2 = item.children[1];
                    if(item2)
                        item2.forceActiveFocus(Qt.TabFocusReason);
                }
                keyLabel.focus = false;
                focus = false;
            }
            Material.roundedScale: root.corner

            function show(opts) {
                buttonValue = opts.value;
                buttonCallback = opts.callback;
                keysIndex = opts.mappingIndex;
                open();
            }

            Label {
                id: keyLabel
                focus: true
                text: qsTr("Press the key to use for this button, or close to cancel.")
                Keys.onReleased: (event) => {
                    var name = Chiaki.settings.changeControllerKey(keyDialog.buttonValue, event.key);
                    keyDialog.buttonCallback(name);
                    keyDialog.close();
                }
            }
        }

        Dialog {
            id: controllerMappingDialog
            property bool resetFocus: true
            property bool resetMapping: false
            parent: Overlay.overlay
            // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
            Material.theme: theme.light ? Material.Light : Material.Dark
            Material.accent: theme.accent
            Material.background: theme.surface
            Material.foreground: theme.foreground
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("Controller Capture")
            modal: true
            standardButtons: Dialog.Close
            closePolicy: Popup.CloseOnPressOutside
            onOpened: {
                controllerLabel.forceActiveFocus(Qt.TabFocusReason);
                Chiaki.beginControllerMapping(resetMapping);
            }
            onClosed: {
                if(resetFocus)
                {
                    if(resetMapping)
                        controllerMappingReset.forceActiveFocus(Qt.TabFocusReason);
                    else
                        controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                    focus = false;
                }
                else
                {
                    resetFocus = true;
                    focus = false;
                }
                if(quitControllerMapping)
                    Chiaki.controllerMappingQuit();
                else
                    quitControllerMapping = true;
            }
            Material.roundedScale: root.corner

            function show(opts) {
                resetMapping = opts.reset;
                open();
            }
            Label {
                id: controllerLabel
                text: qsTr("Press any button on the controller you want to set up.")
            }
        }

        Dialog {
            id: steamControllerMappingDialog
            property bool resetMapping: false
            parent: Overlay.overlay
            // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
            Material.theme: theme.light ? Material.Light : Material.Dark
            Material.accent: theme.accent
            Material.background: theme.surface
            Material.foreground: theme.foreground
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("Controller Managed by Steam")
            modal: true
            standardButtons: Dialog.Close
            closePolicy: Popup.NoAutoClose
            onOpened: {
                steamLabel.forceActiveFocus(Qt.TabFocusReason);
            }
            onClosed: {
                if(resetMapping)
                    controllerMappingReset.forceActiveFocus(Qt.TabFocusReason);
                else
                    controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                focus = false;
            }
            Material.roundedScale: root.corner

            Label {
                id: steamLabel
                wrapMode: TextEdit.Wrap
                text: qsTr("Steam is managing this controller.\nMap it in Steam, or turn off Steam Input for it and try again.")
                Keys.onReturnPressed: steamControllerMappingDialog.close();
                Keys.onEscapePressed: steamControllerMappingDialog.close();
            }
        }

        Connections {
            target: Chiaki

            function onControllerMappingInProgressChanged()
            {
                if(Chiaki.controllerMappingInProgress)
                    openTimer.start();
            }

            function onControllerMappingSteamControllerSelected()
            {
                controllerMappingDialog.resetFocus = false;
                quitControllerMapping = false;
                steamControllerMappingDialog.resetMapping = controllerMappingDialog.resetMapping;
                controllerMappingDialog.close();
                steamControllerMappingDialog.open();
            }
        }
    }
}
