import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Effects
import "controls" as C

import org.streetpea.chiaking

Pane {
    padding: 0
    // The animated backdrop shows through.
    background: null
    id: consolePane
    StackView.onActivated: {
        forceActiveFocus(Qt.TabFocusReason);
        if (lookView && !root.initialAsk) {
            root.initialAsk = true;
            if (lookView.startsWith("settings") || lookView === "about")
                root.showSettingsDialog();
            else if (lookView === "confirm")
                root.showConfirmDialog(qsTr("Delete Console"), qsTr("Are you sure you want to delete this console?"), () => {});
            else if (lookView === "welcome")
                root.showWelcome();
            else if (lookView.startsWith("regist"))
                root.showRegistDialog("192.168.1.50", true);
            else if (lookView === "manual" || lookView === "combo")
                root.showManualHostDialog();
            else if (lookView === "wait")
                stack.replace(stack.get(0), autoConnectViewComponent, {}, StackView.Immediate);
            else if (lookView === "psn")
                root.showPsnView();
            return;
        }
        if(!Chiaki.autoConnect && !root.initialAsk && !Chiaki.window.directStream)
        {
            root.initialAsk = true;
            // The first start, with nothing registered yet: walk through it once.
            if (Chiaki.settings.remotePlayAsk && Chiaki.settings.registeredHosts.length === 0)
                root.showWelcome();
            else
                Chiaki.settings.remotePlayAsk = false;
        }
    }
    // Where the controller's focus is: the menu on top, the row of consoles,
    // or the selected console's actions. navItem is the focused button.
    property string zone: "row"
    property Item navItem: null
    readonly property var topItems: [padButton]
    readonly property var actionItems: visibleHosts === 0 ? [emptyDiscoveryButton, emptyAddButton, emptySignInButton] : [connectButton, wakeButton, restButton, pinButton, removeButton]

    function shown(items) {
        return items.filter(item => item.visible);
    }
    function enterZone(name) {
        if (name === "row") {
            if (visibleHosts === 0)
                return enterZone("actions");
            zone = "row";
            navItem = null;
            return;
        }
        const items = shown(name === "top" ? topItems : actionItems);
        if (!items.length)
            return;
        zone = name;
        navItem = items[0];
    }
    function moveConsole(step) {
        if (!hostsView.currentItem || !hostsView.currentItem.visible)
            return;
        do {
            if (step > 0)
                hostsView.incrementCurrentIndex();
            else
                hostsView.decrementCurrentIndex();
        } while (!hostsView.currentItem.visible);
        rememberSelection();
    }
    function moveAcross(step) {
        if (zone === "row")
            return moveConsole(step);
        const items = shown(zone === "top" ? topItems : actionItems);
        const i = items.indexOf(navItem);
        navItem = items[Math.max(0, Math.min(items.length - 1, i + step))];
    }
    // For screenshots: CHIAKI_NG_LOOK=pad:next selects the next console after a moment.
    Timer {
        interval: 4000
        running: lookView === "pad:next"
        onTriggered: consolePane.moveConsole(1)
    }
    // CHIAKI_NG_LOOK=regist:nav:6 walks the focus six controls down, as the D-pad would.
    Timer {
        property int left: lookView.startsWith("regist:nav:") ? parseInt(lookView.split(":")[2]) : 0
        interval: 300
        repeat: true
        running: left > 0
        onTriggered: {
            const item = consolePane.Window.window.activeFocusItem;
            if (item && --left >= 0)
                item.nextItemInFocusChain().forceActiveFocus(Qt.TabFocusReason);
        }
    }
    Timer {
        interval: 2500
        running: lookView === "error"
        onTriggered: Chiaki.error("Couldn't wake the console", "It didn't answer on this network.")
    }
    // CHIAKI_NG_LOOK=menu shows the stream menu over the home screen, with
    // the focus on the volume and zoom switched on after a moment.
    Loader {
        id: lookMenu
        active: lookView.startsWith("menu")
        z: 10
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: Math.round(158 * root.ui)
        source: "StreamMenu.qml"
        onLoaded: item.initialFocusItem.forceActiveFocus(Qt.TabFocusReason)

        Timer {
            interval: 2500
            running: lookView === "menu:zoom"
            onTriggered: {
                Chiaki.window.videoMode = ChiakiWindow.VideoMode.Zoom;
            }
        }
    }
    // The list is rebuilt whenever anything about a console changes, which
    // resets the view's position. The chosen console is remembered by what
    // identifies it and found again.
    // The menu the PS button brings up over the home screen.
    property bool centerOpen: false
    property int centerIndex: 0
    readonly property var centerItems: [centerSettings, centerRest, centerQuit].filter(item => item.visible)
    function openCenter() {
        padFlyout.close();
        centerIndex = 0;
        centerOpen = true;
    }
    function moveCenter(step) {
        centerIndex = Math.max(0, Math.min(centerItems.length - 1, centerIndex + step));
    }

    property string selectedKey: ""
    function keyOf(host) {
        return host ? (host.mac || host.duid || host.address || host.name || "") : "";
    }
    function rememberSelection() {
        const hosts = Chiaki.hosts;
        const i = hostsView.currentIndex;
        if (i >= 0 && i < hosts.length && hosts[i].display)
            selectedKey = keyOf(hosts[i]);
    }
    function restoreSelection() {
        const hosts = Chiaki.hosts;
        let first = -1;
        for (let i = 0; i < hosts.length; ++i) {
            if (!hosts[i].display)
                continue;
            if (first < 0)
                first = i;
            if (selectedKey !== "" && keyOf(hosts[i]) === selectedKey) {
                if (hostsView.currentIndex !== i)
                    hostsView.currentIndex = i;
                return;
            }
        }
        if (first >= 0) {
            hostsView.currentIndex = first;
            selectedKey = keyOf(hosts[first]);
        }
    }
    // After the bindings have settled: the zone is left only when it stopped making sense.
    function settleZone() {
        if (visibleHosts === 0) {
            if (zone !== "top")
                enterZone("actions");
        } else if (zone === "actions" && (!navItem || !navItem.visible)) {
            enterZone("row");
        } else if (zone === "top" && navItem && !navItem.visible) {
            enterZone("top");
        }
    }
    onVisibleHostsChanged: Qt.callLater(settleZone)
    Connections {
        target: Chiaki
        function onHostsChanged() { Qt.callLater(consolePane.restoreSelection); }
    }
    Component.onCompleted: enterZone("row")

    Keys.onLeftPressed: { if (centerOpen) moveCenter(-1); else moveAcross(-1); root.tick(0); }
    Keys.onRightPressed: { if (centerOpen) moveCenter(1); else moveAcross(1); root.tick(0); }
    Keys.onUpPressed: {
        if (centerOpen)
            return;
        root.tick(0);
        if (zone === "actions")
            enterZone(visibleHosts === 0 ? "top" : "row");
        else if (zone === "row")
            enterZone("top");
    }
    Keys.onDownPressed: {
        if (centerOpen)
            return;
        root.tick(0);
        if (zone === "top")
            enterZone("row");
        else if (zone === "row")
            enterZone("actions");
    }
    Keys.onMenuPressed: root.showSettingsDialog()
    Keys.onReturnPressed: {
        root.tick(1);
        if (centerOpen)
            centerItems[centerIndex].clicked();
        else if (zone !== "row" && navItem)
            navItem.clicked();
        else if (current)
            current.connectToHost();
    }
    Keys.onYesPressed: if (current) current.wakeUpHost()
    Keys.onNoPressed: if (current) current.deleteHost()
    Keys.onEscapePressed: {
        root.tick(2);
        // Back closes the menu, or steps out of the top row or the actions; from the consoles it opens the menu.
        if (centerOpen)
            centerOpen = false;
        else if (zone !== "row" && visibleHosts > 0)
            enterZone("row");
        else
            openCenter();
    }
    Keys.onPressed: (event) => {
        if (event.modifiers)
            return;
        switch (event.key) {
        case Qt.Key_PageUp:
            if (current) current.setConsolePin();
            event.accepted = true;
            break;
        case Qt.Key_PageDown:
            if (Chiaki.settings.psnAuthToken) Chiaki.refreshPsnToken();
            event.accepted = true;
            break;
        case Qt.Key_F2:
            root.showManualHostDialog();
            event.accepted = true;
            break;
        // A keyboard has no Yes, No, or Menu key, so the controller's actions
        // get a letter each.
        case Qt.Key_W:
            if (current) current.wakeUpHost();
            event.accepted = true;
            break;
        case Qt.Key_Delete:
            if (current) current.deleteHost();
            event.accepted = true;
            break;
        case Qt.Key_P:
            if (current) current.setConsolePin();
            event.accepted = true;
            break;
        case Qt.Key_S:
            root.showSettingsDialog();
            event.accepted = true;
            break;
        case Qt.Key_HomePage:
            // The controller's PS button.
            if (centerOpen)
                centerOpen = false;
            else
                openCenter();
            event.accepted = true;
            break;
        }
    }

    readonly property int visibleHosts: {
        let n = 0;
        for (let i = 0; i < Chiaki.hosts.length; ++i)
            if (Chiaki.hosts[i].display)
                ++n;
        return n;
    }
    readonly property real u: root.ui
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1);
    }
    readonly property real sideMargin: Math.round(Math.max(48 * u, width * 0.06))
    readonly property real tile: Math.round(168 * u)
    // The selected console; the panel under the row describes it.
    readonly property Item current: hostsView.currentItem && hostsView.currentItem.visible ? hostsView.currentItem : null

    // Header: the app's name, everything that isn't about one console, the time.
    Item {
        id: toolBar
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: Math.round(76 * consolePane.u)

        RowLayout {
            anchors {
                fill: parent
                leftMargin: consolePane.sideMargin
                rightMargin: consolePane.sideMargin - 16 * consolePane.u
            }
            spacing: Math.round(6 * consolePane.u)

            Label {
                text: "Farplay"
                font.pixelSize: Math.round(22 * consolePane.u)
                font.bold: true
            }

            Label {
                Layout.leftMargin: 8 * consolePane.u
                text: qsTr("Remote Play")
                color: theme.muted
                font.pixelSize: Math.round(18 * consolePane.u)
            }

            Item { Layout.fillWidth: true }

            // The controller in hand: its picture and its battery, with a bolt while it charges.
            // Choosing it opens the details.
            AbstractButton {
                id: padButton
                readonly property var pad: Chiaki.controllers.length > 0 ? Chiaki.controllers[0] : null
                readonly property bool lit: consolePane.navItem === padButton || hovered
                Layout.leftMargin: 10 * consolePane.u
                visible: pad !== null
                focusPolicy: Qt.NoFocus
                leftPadding: Math.round(14 * consolePane.u)
                rightPadding: Math.round(14 * consolePane.u)
                implicitHeight: Math.round(46 * consolePane.u)
                onClicked: padFlyout.opened ? padFlyout.close() : padFlyout.open()

                background: Rectangle {
                    radius: height / 2
                    color: padButton.lit ? theme.foreground : "transparent"

                    Behavior on color { ColorAnimation { duration: 140 } }
                }

                contentItem: RowLayout {
                    spacing: Math.round(10 * consolePane.u)

                    C.GamepadIcon {
                        color: padButton.lit ? theme.background : theme.foreground
                    }

                    C.BatteryIcon {
                        visible: padButton.pad !== null && (padButton.pad.charging || padButton.pad.batteryPercent >= 0)
                        percent: padButton.pad ? padButton.pad.batteryPercent : -1
                        charging: padButton.pad ? padButton.pad.charging : false
                        color: padButton.lit ? theme.background : theme.foreground
                    }
                }
            }

            // Who is signed in to PSN.
            RowLayout {
                Layout.leftMargin: 18 * consolePane.u
                spacing: Math.round(8 * consolePane.u)
                visible: Chiaki.settings.psnAuthToken !== "" || lookAccount !== ""

                C.Avatar {
                    source: lookAccount !== "" ? lookAvatar
                          : Chiaki.settings.psnAuthToken && !Chiaki.settings.streamerMode ? Chiaki.settings.psnAvatarUrl : ""
                    name: lookAccount !== "" ? lookAccount : Chiaki.settings.streamerMode ? "" : Chiaki.settings.psnOnlineId
                }

                Label {
                    text: lookAccount !== "" ? lookAccount
                        : Chiaki.settings.streamerMode ? qsTr("PSN") : (Chiaki.settings.psnOnlineId || qsTr("PSN"))
                    font.pixelSize: Math.round(16 * consolePane.u)
                }
            }

            Label {
                id: clock
                Layout.leftMargin: 18 * consolePane.u
                Layout.rightMargin: 16 * consolePane.u
                font.pixelSize: Math.round(20 * consolePane.u)
                function tick() { text = Qt.formatTime(new Date(), "HH:mm"); }
                Component.onCompleted: tick()

                // A clock has nothing to react to but time; it rests with the view.
                Timer {
                    interval: 5000
                    repeat: true
                    running: consolePane.visible
                    onTriggered: clock.tick()
                }
            }
        }
    }

    Popup {
        id: padFlyout
        readonly property var pad: padButton.pad
        parent: Overlay.overlay
        // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
        Material.theme: theme.light ? Material.Light : Material.Dark
        Material.accent: theme.accent
        Material.background: theme.surface
        Material.foreground: theme.foreground
        // Under the chip, its right edge on the chip's.
        x: Math.round(Math.max(12, padButton.mapToItem(root, padButton.width, 0).x - width))
        // Clear of the chip's highlight, which is larger than the chip while it is in focus.
        y: Math.round(padButton.mapToItem(root, 0, padButton.height).y + 22 * consolePane.u)
        padding: Math.round(22 * consolePane.u)
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        onClosed: consolePane.forceActiveFocus(Qt.TabFocusReason)
        onPadChanged: if (!pad) close()

        // For screenshots: CHIAKI_NG_LOOK=padfly shows it open.
        Timer { interval: 1500; running: lookView === "padfly"; onTriggered: padFlyout.open() }

        background: Rectangle {
            radius: root.corner * 1.3
            color: theme.surface
            border.color: theme.border
        }
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 140 }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 100 }
        }

        contentItem: ColumnLayout {
            spacing: Math.round(14 * consolePane.u)
            Keys.onReturnPressed: padFlyout.close()
            Keys.onEscapePressed: padFlyout.close()

            RowLayout {
                spacing: Math.round(14 * consolePane.u)

                C.GamepadIcon {
                    implicitWidth: Math.round(46 * consolePane.u)
                    implicitHeight: Math.round(32 * consolePane.u)
                }

                Label {
                    text: padFlyout.pad ? (padFlyout.pad.name || qsTr("Controller")) : ""
                    font.pixelSize: Math.round(20 * consolePane.u)
                    font.bold: true
                }
            }

            GridLayout {
                columns: 2
                columnSpacing: Math.round(28 * consolePane.u)
                rowSpacing: Math.round(8 * consolePane.u)

                Label { text: qsTr("Connection"); color: theme.muted; font.pixelSize: Math.round(15 * consolePane.u) }
                Label {
                    text: padFlyout.pad && padFlyout.pad.bluetooth ? qsTr("Bluetooth") : qsTr("USB")
                    font.pixelSize: Math.round(15 * consolePane.u)
                }

                Label { text: qsTr("Power"); color: theme.muted; font.pixelSize: Math.round(15 * consolePane.u) }
                RowLayout {
                    spacing: Math.round(10 * consolePane.u)

                    C.BatteryIcon {
                        visible: padFlyout.pad !== null && (padFlyout.pad.charging || padFlyout.pad.batteryPercent >= 0)
                        percent: padFlyout.pad ? padFlyout.pad.batteryPercent : -1
                        charging: padFlyout.pad ? padFlyout.pad.charging : false
                    }

                    Label {
                        font.pixelSize: Math.round(15 * consolePane.u)
                        text: {
                            const pad = padFlyout.pad;
                            if (!pad)
                                return "";
                            const level = pad.batteryPercent >= 0 ? qsTr("%1%").arg(pad.batteryPercent) : "";
                            if (pad.charging)
                                return level ? qsTr("Charging, %1").arg(level) : qsTr("On external power");
                            if (level)
                                return pad.batteryPercent <= 20 ? qsTr("%1, low").arg(level) : level;
                            return qsTr("Not reported");
                        }
                    }
                }

            }

            C.ActionButton {
                Layout.alignment: Qt.AlignRight
                text: qsTr("Controller Settings")
                onClicked: {
                    padFlyout.close();
                    root.showSettingsDialog();
                }
            }
        }
    }

    // The consoles, in a row. The selected one grows, takes a ring and a glow.
    ListView {
        id: hostsView
        keyNavigationWraps: true
        orientation: ListView.Horizontal
        anchors {
            top: toolBar.bottom
            topMargin: Math.round(Math.max(24 * consolePane.u, consolePane.height * 0.07))
            left: parent.left
            right: parent.right
        }
        height: Math.round(consolePane.tile * 1.3 + 28 * consolePane.u)
        leftMargin: consolePane.sideMargin
        rightMargin: consolePane.sideMargin
        visible: consolePane.visibleHosts > 0
        highlightMoveDuration: 260
        preferredHighlightBegin: consolePane.sideMargin
        preferredHighlightEnd: width - consolePane.sideMargin
        highlightRangeMode: ListView.ApplyRange
        model: Chiaki.hosts
        onCountChanged: {
            if(!hostsView.currentItem)
                hostsView.incrementCurrentIndex();
            if(!hostsView.currentItem)
                return;
            if(!hostsView.currentItem.visible)
            {
                for(let i = 0; i < hostsView.count; i++)
                {
                    hostsView.incrementCurrentIndex()
                    if(hostsView.currentItem.visible)
                    {
                        break;
                    }
                }
            }
        }
        delegate: Item {
            id: delegate
            visible: modelData.display
            width: modelData.display ? Math.round(consolePane.tile * (raised ? 1.3 : 1.0) + 24 * consolePane.u) : 0
            height: ListView.view ? ListView.view.height : 0

            // The list is rebuilt whenever a console reports in; this tells
            // the same console from another one.
            readonly property string hostKey: (modelData.mac || modelData.address || modelData.name || "") + "/" + index
            readonly property var host: modelData
            readonly property bool selected: ListView.isCurrentItem
            // The selected console stands out only while the focus is on it or its actions.
            readonly property bool raised: selected && consolePane.zone !== "top"
            readonly property bool standby: modelData.state === "standby"
            readonly property bool ready: modelData.state === "ready"
            // A registered console can be woken when it is resting or out of sight, and sent to rest when it is on.
            // A wake-up was sent and the console hasn't answered as on yet.
            readonly property bool waking: modelData.waking === true
            readonly property bool canWake: modelData.registered && !modelData.duid && (!modelData.discovered || standby) && !waking
            readonly property bool canRest: modelData.registered && !modelData.duid && modelData.discovered && ready
            // What it is running, if it says: the store has a cover for every title.
            readonly property string coverUrl: ready && modelData.titleId
                ? "https://store.playstation.com/store/api/chihiro/00_09_000/titlecontainer/US/en/999/%1_00/image?w=512&h=512".arg(modelData.titleId)
                : ""
            readonly property bool canRemove: modelData.manual || (modelData.discovered && !modelData.registered)
            readonly property string title: modelData.name || modelData.address || qsTr("Console")
            readonly property string statusText: {
                if (modelData.duid)
                    return modelData.discovered ? qsTr("Ready to register, no code needed") : qsTr("Remote via PSN");
                if (waking)
                    return qsTr("Waking up…");
                if (ready)
                    return modelData.app ? qsTr("Playing %1").arg(modelData.app) : qsTr("On and ready");
                if (standby)
                    return qsTr("In rest mode");
                return qsTr("Not seen on this network");
            }
            readonly property color statusColor: waking ? theme.accent
                                               : modelData.duid ? theme.colors.blue
                                               : ready ? theme.colors.green
                                               : standby ? theme.colors.orange
                                               : theme.muted
            readonly property string details: {
                let parts = [];
                if (modelData.ps5 !== undefined)
                    parts.push(modelData.ps5 ? "PlayStation 5" : "PlayStation 4");
                if (modelData.address)
                    parts.push(Chiaki.settings.streamerMode ? qsTr("address hidden") : modelData.address);
                if (modelData.mac)
                    parts.push(Chiaki.settings.streamerMode ? qsTr("ID hidden") : modelData.mac);
                parts.push(modelData.registered ? qsTr("registered") : qsTr("not registered yet"));
                if (modelData.manual)
                    parts.push(qsTr("added by address"));
                return parts.join("  ·  ");
            }
            readonly property string nextStep: {
                if (!modelData.registered && modelData.duid && modelData.discovered)
                    return qsTr("You are signed in to PSN, so this console registers without a code. Choose Register and confirm.");
                if (waking)
                    return qsTr("The console is starting. This takes about 20 seconds; connect whenever you like.");
                if (canWake)
                    return qsTr("Connect to wake it and start playing, or wake it now and connect later.");
                if (standby)
                    return qsTr("Connecting wakes it from rest mode, which takes a few seconds.");
                return "";
            }

            function connectToHost() {
                if(modelData.discovered)
                    Chiaki.connectToHost(index, modelData.name);
                else
                    Chiaki.connectToHost(index);
            }

            function wakeUpHost() {
                if(canWake)
                    Chiaki.wakeUpHost(index, modelData.discovered ? modelData.name : "");
            }

            function restHost() {
                if(canRest)
                    Chiaki.restHost(index, modelData.name);
            }

            function deleteHost() {
                if (modelData.manual)
                    root.showConfirmDialog(qsTr("Delete Console"), qsTr("Remove this console from the list?\nIts registration is kept, so you can add it again later."), () => {Chiaki.deleteHost(index)});
                else if (modelData.discovered && !modelData.registered)
                    root.showConfirmDialog(qsTr("Hide Console"), qsTr("Hide this console from the list?") + "\n\n" + qsTr("You can bring it back in Settings, under Consoles, Hidden Consoles."), () => Chiaki.hideHost(modelData.mac, modelData.name));
            }

            function setConsolePin() {
                root.showConsolePinDialog(index);
            }

            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutQuart } }

            Item {
                id: card
                anchors {
                    left: parent.left
                    bottom: parent.bottom
                    bottomMargin: Math.round(20 * consolePane.u)
                }
                width: Math.round(consolePane.tile * (delegate.raised ? 1.3 : 1.0))
                height: width
                scale: cardMouse.pressed ? 0.97 : 1.0
                readonly property real round: Math.round(root.corner * 1.5)
                // 0 to 1 and back, slowly: the selected console floats on it.
                property real bob: 0

                Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutQuart } }
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                SequentialAnimation on bob {
                    running: delegate.raised && consolePane.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: 1; duration: 2600; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0; duration: 2600; easing.type: Easing.InOutSine }
                }

                // The selected tile throws the accent's light on the floor,
                // the others an ordinary shadow.
                RectangularShadow {
                    anchors.fill: plate
                    radius: plate.radius
                    offset.y: Math.round((delegate.raised ? 14 : 6) * consolePane.u)
                    blur: Math.round((delegate.raised ? 46 : 18) * consolePane.u)
                    spread: delegate.raised ? Math.round(2 * consolePane.u) : 0
                    color: delegate.raised ? Qt.alpha(theme.accent, theme.light ? 0.55 : 0.60 + 0.15 * card.bob)
                                           : Qt.alpha("black", theme.light ? 0.18 : 0.35)

                    Behavior on blur { NumberAnimation { duration: 260; easing.type: Easing.OutQuart } }
                }

                Rectangle {
                    id: plate
                    anchors.fill: parent
                    radius: card.round
                    border.width: 1
                    border.color: Qt.alpha(theme.foreground, 0.16)
                    // Lit from above, so the dark console drawing stands out.
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: consolePane.mix(theme.surface, theme.light ? theme.background : theme.foreground, theme.light ? 0.6 : 0.34) }
                        GradientStop { position: 0.72; color: consolePane.mix(theme.surface, theme.accent, 0.16) }
                        GradientStop { position: 1.0; color: consolePane.mix(theme.surface, theme.background, 0.35) }
                    }
                }

                // The console's own light, pooled behind it: steady when on,
                // breathing in rest mode.
                Item {
                    id: stage
                    anchors {
                        fill: parent
                        margins: Math.round(12 * consolePane.u)
                        bottomMargin: Math.round(38 * consolePane.u)
                    }

                    RectangularShadow {
                        anchors {
                            horizontalCenter: parent.horizontalCenter
                            verticalCenter: parent.verticalCenter
                            verticalCenterOffset: parent.height * 0.16
                        }
                        width: parent.width * 0.62
                        height: parent.height * 0.10
                        radius: height / 2
                        blur: parent.width * 0.36
                        color: delegate.statusColor
                        opacity: !delegate.ready && !delegate.standby ? 0.0
                               : delegate.raised ? (delegate.standby ? 0.25 + 0.4 * card.bob : 0.6 + 0.15 * card.bob)
                               : 0.4

                        Behavior on opacity { NumberAnimation { duration: 260 } }
                    }

                    Image {
                        id: art
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        fillMode: Image.PreserveAspectFit
                        source: "image://svg/console-ps" + (modelData.ps5 ? "5" : "4") + (delegate.standby ? "#light_standby" : "#light_on")
                        sourceSize: Qt.size(Math.round(consolePane.tile * 1.3), Math.round(consolePane.tile * 1.3))
                        // It floats while selected and leans after the pointer. The lean eases in and
                        // out: taken straight from the pointer it jumped when the pointer arrived or left,
                        // which looked like the floating starting over.
                        property real leanX: cardMouse.containsMouse ? (cardMouse.mouseX / card.width - 0.5) * 10 * consolePane.u : 0
                        property real leanY: cardMouse.containsMouse ? (cardMouse.mouseY / card.height - 0.5) * 6 * consolePane.u : 0
                        Behavior on leanX { SmoothedAnimation { duration: 320; velocity: -1 } }
                        Behavior on leanY { SmoothedAnimation { duration: 320; velocity: -1 } }
                        transform: Translate {
                            x: art.leanX
                            y: (delegate.raised ? -5 * consolePane.u * card.bob : 0) + art.leanY
                        }
                        // What the console is running takes its place, once the cover has arrived.
                        opacity: cover.status === Image.Ready ? 0.0 : 1.0

                        Behavior on opacity { NumberAnimation { duration: 260 } }
                    }

                    // The console's light strip glows: a soft bloom over the drawing that
                    // breathes, slowly and deeply in rest mode, lightly when it is on.
                    Image {
                        id: lightStrip
                        anchors.centerIn: parent
                        // Square, like the drawing it is cut from, so it can serve as a mask as it is.
                        width: Math.min(parent.width, parent.height)
                        height: width
                        fillMode: Image.PreserveAspectFit
                        source: "image://svg/console-ps" + (modelData.ps5 ? "5" : "4") + (delegate.standby ? "#light_standby:only" : "#light_on:only")
                        sourceSize: art.sourceSize
                        visible: false
                    }

                    MultiEffect {
                        id: bloom
                        anchors.fill: lightStrip
                        source: lightStrip
                        // Behind the drawing: the light spills out around the console's body
                        // instead of washing over it.
                        z: -2
                        property real breath: 0
                        visible: (delegate.ready || delegate.standby) && art.opacity > 0
                        opacity: art.opacity * (delegate.standby ? 0.2 + 0.8 * breath : 0.55 + 0.45 * breath)
                        blurEnabled: true
                        blur: 1.0
                        blurMax: Math.round(40 * consolePane.u)
                        brightness: 0.5
                        scale: 1.06 + 0.04 * breath
                        transform: Translate {
                            x: art.leanX
                            y: (delegate.raised ? -5 * consolePane.u * card.bob : 0) + art.leanY
                        }

                        SequentialAnimation on breath {
                            running: bloom.visible && consolePane.visible && Qt.application.state === Qt.ApplicationActive
                            loops: Animation.Infinite
                            NumberAnimation { to: 1; duration: delegate.standby ? 2400 : 1500; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0; duration: delegate.standby ? 2400 : 1500; easing.type: Easing.InOutSine }
                        }
                    }

                    // A streak of light runs the length of the strip, like the trail of a light
                    // cycle: a bright beam cut to the part of the strip that is in view.
                    Image {
                        id: stripShown
                        anchors.fill: lightStrip
                        source: "image://svg/console-ps" + (modelData.ps5 ? "5" : "4") + (delegate.standby ? "#light_standby:shown" : "#light_on:shown")
                        sourceSize: art.sourceSize
                        visible: false
                    }

                    Item {
                        id: streak
                        anchors.fill: lightStrip
                        z: 1
                        visible: bloom.visible
                        opacity: art.opacity
                        transform: Translate {
                            x: art.leanX
                            y: (delegate.raised ? -5 * consolePane.u * card.bob : 0) + art.leanY
                        }
                        layer.enabled: visible
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: stripShown
                        }

                        Rectangle {
                            id: beam
                            width: parent.width * 0.42
                            height: parent.height
                            x: lookView === "pad:beam" ? parent.width * 0.3 : -width
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 0.75; color: Qt.alpha("white", 0.55) }
                                GradientStop { position: 0.92; color: "white" }
                                GradientStop { position: 1.0; color: "transparent" }
                            }

                            SequentialAnimation on x {
                                // CHIAKI_NG_LOOK=pad:beam holds the beam mid-strip for a screenshot
                                running: lookView !== "pad:beam" && streak.visible && consolePane.visible && Qt.application.state === Qt.ApplicationActive
                                loops: Animation.Infinite
                                NumberAnimation {
                                    from: -beam.width
                                    to: streak.width
                                    duration: delegate.standby ? 2600 : 1300
                                    easing.type: Easing.InOutQuad
                                }
                                PauseAnimation { duration: delegate.standby ? 2800 : 1100 }
                            }
                        }
                    }

                    Image {
                        id: cover
                        anchors.fill: parent
                        source: delegate.coverUrl
                        sourceSize: Qt.size(512, 512)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: status === Image.Ready ? 1.0 : 0.0

                        Behavior on opacity { NumberAnimation { duration: 260 } }
                    }
                }

                // A sheen across the top half, like glass.
                Rectangle {
                    anchors {
                        fill: parent
                        margins: 1
                    }
                    radius: card.round - 1
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.alpha("white", theme.light ? 0.35 : 0.10) }
                        GradientStop { position: 0.45; color: Qt.alpha("white", 0.0) }
                    }
                }

                RowLayout {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        margins: Math.round(16 * consolePane.u)
                        bottomMargin: Math.round(13 * consolePane.u)
                    }
                    spacing: Math.round(8 * consolePane.u)

                    Rectangle {
                        implicitWidth: Math.round(9 * consolePane.u)
                        implicitHeight: implicitWidth
                        radius: implicitWidth / 2
                        color: delegate.statusColor
                    }

                    Label {
                        Layout.fillWidth: true
                        text: delegate.title
                        font.pixelSize: Math.round(14 * consolePane.u)
                        font.bold: true
                        elide: Text.ElideRight
                    }
                }

                // Consoles that aren't selected sit back in the dark.
                Rectangle {
                    anchors.fill: parent
                    radius: card.round
                    color: theme.background
                    opacity: delegate.raised || cardMouse.containsMouse ? 0.0 : delegate.selected ? 0.15 : 0.38

                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }

                // The focus: a ring standing a little off the tile.
                Rectangle {
                    anchors {
                        fill: parent
                        margins: -Math.round(6 * consolePane.u)
                    }
                    radius: card.round + Math.round(6 * consolePane.u)
                    color: "transparent"
                    border.width: Math.max(2, Math.round(3 * consolePane.u))
                    border.color: theme.foreground
                    opacity: !delegate.selected ? 0.0 : consolePane.zone === "row" ? 1.0 : 0.4

                    Behavior on opacity { NumberAnimation { duration: 180 } }
                }

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (delegate.selected)
                            delegate.connectToHost();
                        else {
                            hostsView.currentIndex = index;
                            consolePane.rememberSelection();
                        }
                    }
                }
            }
        }
    }

    // The selected console: what it is, how it is doing, and what you can do.
    // Its name and status cross-fade when another console is selected.
    component HostText: ColumnLayout {
        property var info: null
        spacing: Math.round(10 * consolePane.u)
        opacity: 0
        visible: opacity > 0
        property real shift: 0
        transform: Translate { x: shift }

        Label {
            Layout.fillWidth: true
            text: info ? info.title : ""
            font.pixelSize: Math.round(40 * consolePane.u)
            font.bold: true
            elide: Text.ElideRight
        }

        RowLayout {
            spacing: Math.round(10 * consolePane.u)

            Rectangle {
                implicitWidth: Math.round(11 * consolePane.u)
                implicitHeight: implicitWidth
                radius: implicitWidth / 2
                color: info ? info.statusColor : "transparent"
                visible: !(info && info.waking)
            }

            C.Spinner {
                implicitWidth: Math.round(22 * consolePane.u)
                implicitHeight: implicitWidth
                visible: info !== null && info !== undefined && info.waking === true
                running: visible
            }

            Label {
                text: info ? info.statusText : ""
                color: info ? info.statusColor : theme.muted
                font.pixelSize: Math.round(19 * consolePane.u)
            }
        }

        Label {
            Layout.fillWidth: true
            text: info ? info.details : ""
            color: theme.muted
            font.pixelSize: Math.round(15 * consolePane.u)
            elide: Text.ElideRight
        }
    }

    ColumnLayout {
        id: detail
        anchors {
            top: hostsView.bottom
            topMargin: Math.round(14 * consolePane.u)
            left: parent.left
            leftMargin: consolePane.sideMargin
            right: parent.right
            rightMargin: consolePane.sideMargin
        }
        spacing: Math.round(10 * consolePane.u)
        visible: consolePane.current !== null

        readonly property var info: consolePane.current ? ({
            key: consolePane.current.hostKey,
            title: consolePane.current.title,
            statusText: consolePane.current.statusText,
            statusColor: consolePane.current.statusColor,
            waking: consolePane.current.waking,
            details: consolePane.current.details
        }) : null
        readonly property var blocks: [textA, textB]
        property int front: 0
        property int lastIndex: -1
        onInfoChanged: {
            if (!info)
                return;
            const shown = blocks[front];
            const index = hostsView.currentIndex;
            if (!shown.info || shown.info.key === info.key) {
                // The same console with news, or the first one: no fuss.
                shown.info = info;
                shown.opacity = 1;
                shown.shift = 0;
                lastIndex = index;
                return;
            }
            const way = index < lastIndex ? -1 : 1;
            lastIndex = index;
            front = 1 - front;
            const next = blocks[front];
            next.info = info;
            swap.stop();
            fadeOut.target = shown;
            slideOut.target = shown;
            slideOut.to = -way * Math.round(28 * consolePane.u);
            fadeIn.target = next;
            slideIn.target = next;
            slideIn.from = way * Math.round(28 * consolePane.u);
            swap.start();
        }

        ParallelAnimation {
            id: swap
            NumberAnimation { id: fadeOut; property: "opacity"; to: 0; duration: 130; easing.type: Easing.OutCubic }
            NumberAnimation { id: slideOut; property: "shift"; duration: 130; easing.type: Easing.InCubic }
            NumberAnimation { id: fadeIn; property: "opacity"; to: 1; duration: 280; easing.type: Easing.OutCubic }
            NumberAnimation { id: slideIn; property: "shift"; to: 0; duration: 280; easing.type: Easing.OutQuart }
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: Math.max(textA.implicitHeight, textB.implicitHeight)

            HostText {
                id: textA
                width: parent.width
            }

            HostText {
                id: textB
                width: parent.width
            }
        }

        RowLayout {
            Layout.topMargin: Math.round(14 * consolePane.u)
            spacing: Math.round(10 * consolePane.u)

            C.ActionButton {
                id: connectButton
                text: consolePane.current && (consolePane.current.host.registered || (consolePane.current.host.duid && !consolePane.current.host.discovered)) ? qsTr("Connect") : qsTr("Register")
                // The default while the row has the focus: pressing the button connects.
                primary: consolePane.zone === "row"
                focused: consolePane.navItem === connectButton
                onClicked: if (consolePane.current) consolePane.current.connectToHost()
            }

            C.ActionButton {
                id: wakeButton
                text: qsTr("Wake")
                focused: consolePane.navItem === wakeButton
                visible: consolePane.current !== null && consolePane.current.canWake
                onClicked: if (consolePane.current) consolePane.current.wakeUpHost()
            }

            C.ActionButton {
                id: restButton
                text: qsTr("Rest Mode")
                focused: consolePane.navItem === restButton
                visible: consolePane.current !== null && consolePane.current.canRest
                onClicked: if (consolePane.current) consolePane.current.restHost()
            }

            C.ActionButton {
                id: pinButton
                text: qsTr("Console PIN")
                focused: consolePane.navItem === pinButton
                visible: consolePane.current !== null && consolePane.current.host.registered
                onClicked: if (consolePane.current) consolePane.current.setConsolePin()
            }

            C.ActionButton {
                id: removeButton
                text: consolePane.current && consolePane.current.host.manual ? qsTr("Delete") : qsTr("Hide")
                focused: consolePane.navItem === removeButton
                visible: consolePane.current !== null && consolePane.current.canRemove
                onClicked: if (consolePane.current) consolePane.current.deleteHost()
            }
        }

        Label {
            Layout.topMargin: Math.round(8 * consolePane.u)
            Layout.maximumWidth: Math.round(760 * consolePane.u)
            Layout.fillWidth: true
            visible: text !== ""
            text: consolePane.current ? consolePane.current.nextStep : ""
            color: theme.muted
            font.pixelSize: Math.round(15 * consolePane.u)
            wrapMode: Text.WordWrap
        }
    }

    // Nothing to list yet: say why, and what to do about it.
    ColumnLayout {
        anchors.centerIn: parent
        spacing: Math.round(10 * consolePane.u)
        visible: consolePane.visibleHosts === 0

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: Chiaki.discoveryEnabled ? qsTr("Looking for consoles…") : qsTr("No consoles yet")
            font.pixelSize: Math.round(30 * consolePane.u)
            font.bold: true

            // Breathes while the search runs.
            SequentialAnimation on opacity {
                running: Chiaki.discoveryEnabled && consolePane.visibleHosts === 0
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 0.55; duration: 1400; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
            }
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            color: theme.muted
            font.pixelSize: Math.round(18 * consolePane.u)
            text: Chiaki.discoveryEnabled
                ? qsTr("Consoles on this network appear here by themselves.")
                : qsTr("Discovery is off, so nothing is being searched for.")
        }

        // What it takes for a console to show up, one step a line.
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(14 * consolePane.u)
            implicitWidth: steps.implicitWidth + Math.round(56 * consolePane.u)
            implicitHeight: steps.implicitHeight + Math.round(44 * consolePane.u)
            radius: root.corner
            color: Qt.alpha(theme.surface, 0.55)
            border.color: theme.border

            ColumnLayout {
                id: steps
                anchors.centerIn: parent
                spacing: Math.round(16 * consolePane.u)

                Repeater {
                    model: Chiaki.discoveryEnabled ? [
                        { title: qsTr("Turn the console on, or leave it in rest mode"), note: "" },
                        { title: qsTr("Enable Remote Play on the console"), note: qsTr("Settings  ›  System  ›  Remote Play") },
                        { title: qsTr("Keep it on the same network as this computer"), note: qsTr("Elsewhere? Add it by address, or sign in to PSN.") }
                    ] : [
                        { title: qsTr("Turn discovery back on"), note: qsTr("Choose Turn Discovery On below.") },
                        { title: qsTr("Or add a console by its address"), note: qsTr("For a console on another network or behind a VPN.") }
                    ]

                    RowLayout {
                        id: step
                        required property var modelData
                        required property int index
                        spacing: Math.round(16 * consolePane.u)

                        Rectangle {
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: Math.round(28 * consolePane.u)
                            implicitHeight: implicitWidth
                            radius: implicitWidth / 2
                            color: "transparent"
                            border.color: theme.accent

                            Label {
                                anchors.centerIn: parent
                                text: step.index + 1
                                color: theme.accent
                                font.pixelSize: Math.round(14 * consolePane.u)
                                font.bold: true
                            }
                        }

                        ColumnLayout {
                            spacing: Math.round(3 * consolePane.u)

                            Label {
                                text: step.modelData.title
                                font.pixelSize: Math.round(17 * consolePane.u)
                            }

                            Label {
                                visible: text !== ""
                                text: step.modelData.note
                                color: theme.muted
                                font.pixelSize: Math.round(14 * consolePane.u)
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Math.round(18 * consolePane.u)
            spacing: Math.round(10 * consolePane.u)

            C.ActionButton {
                id: emptyAddButton
                text: qsTr("Add Console by Address")
                focused: consolePane.navItem === emptyAddButton
                onClicked: root.showManualHostDialog()
            }

            C.ActionButton {
                id: emptyDiscoveryButton
                focused: consolePane.navItem === emptyDiscoveryButton
                text: qsTr("Turn Discovery On")
                visible: !Chiaki.discoveryEnabled
                onClicked: Chiaki.discoveryEnabled = true
            }

            C.ActionButton {
                id: emptySignInButton
                focused: consolePane.navItem === emptySignInButton
                text: qsTr("Sign in to PSN")
                visible: !Chiaki.settings.psnAuthToken
                onClicked: root.showPSNTokenDialog(false)
            }
        }
    }

    // Status line: discovery, how to move, and the version.
    Item {
        id: statusBar
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: Math.round(52 * consolePane.u)

        RowLayout {
            anchors {
                fill: parent
                leftMargin: consolePane.sideMargin
                rightMargin: consolePane.sideMargin
            }
            spacing: Math.round(20 * consolePane.u)

            AbstractButton {
                id: discoveryToggle
                focusPolicy: Qt.NoFocus
                checkable: true
                checked: Chiaki.discoveryEnabled
                onToggled: Chiaki.discoveryEnabled = !Chiaki.discoveryEnabled

                contentItem: RowLayout {
                    spacing: Math.round(8 * consolePane.u)

                    Rectangle {
                        implicitWidth: Math.round(9 * consolePane.u)
                        implicitHeight: implicitWidth
                        radius: implicitWidth / 2
                        color: Chiaki.discoveryEnabled ? theme.colors.green : theme.muted
                    }

                    Label {
                        text: Chiaki.discoveryEnabled ? qsTr("Looking for consoles on this network") : qsTr("Discovery is off")
                        color: discoveryToggle.hovered ? theme.foreground : theme.muted
                        font.pixelSize: Math.round(14 * consolePane.u)
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Repeater {
                model: [
                    { glyph: "cross", pad: "", key: "Enter", text: consolePane.zone === "row" ? qsTr("Connect") : qsTr("Select") },
                    { glyph: "", pad: "PS", key: "Esc", text: qsTr("Menu") }
                ]

                RowLayout {
                    required property var modelData
                    spacing: Math.round(8 * consolePane.u)

                    C.KeyHint { glyph: modelData.glyph; pad: modelData.pad; key: modelData.key }
                    Label {
                        text: modelData.text
                        color: theme.muted
                        font.pixelSize: Math.round(14 * consolePane.u)
                    }
                }
            }

            Label {
                text: qsTr("Version %1").arg(Qt.application.version)
                color: theme.muted
                font.pixelSize: Math.round(14 * consolePane.u)
            }
        }
    }

    // The PS button's menu: the home screen dims and the things that are about
    // the app as a whole come up, as on the console.
    Item {
        id: controlCenter
        anchors.fill: parent
        opacity: consolePane.centerOpen ? 1.0 : 0.0
        visible: opacity > 0
        z: 10

        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        // The home screen sinks into the dark, deepest where the menu sits.
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha("#05050a", 0.50) }
                GradientStop { position: 0.55; color: Qt.alpha("#05050a", 0.72) }
                GradientStop { position: 1.0; color: Qt.alpha("#05050a", 0.92) }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onClicked: consolePane.centerOpen = false
            }
        }

        // A wash of the theme's colour rising from the bottom edge.
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: parent.height * 0.45
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.alpha(theme.accent, 0.22) }
            }
        }

        ColumnLayout {
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Math.round((consolePane.centerOpen ? 96 : 56) * consolePane.u)
            }
            spacing: Math.round(8 * consolePane.u)

            Behavior on anchors.bottomMargin { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

            Label {
                Layout.alignment: Qt.AlignHCenter
                text: clock.text
                color: "white"
                font.pixelSize: Math.round(84 * consolePane.u)
                font.weight: Font.Light
            }

            Label {
                Layout.alignment: Qt.AlignHCenter
                Layout.bottomMargin: Math.round(34 * consolePane.u)
                text: { clock.text; return new Date().toLocaleDateString(Qt.locale(), "dddd d MMMM"); }
                color: Qt.alpha("white", 0.65)
                font.pixelSize: Math.round(20 * consolePane.u)
                font.capitalization: Font.Capitalize
            }

            // The dock the buttons stand in.
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: dockRow.implicitWidth + Math.round(72 * consolePane.u)
                implicitHeight: dockRow.implicitHeight + Math.round(64 * consolePane.u)
                radius: Math.round(36 * consolePane.u)
                color: Qt.alpha("white", 0.07)
                border.width: 1
                border.color: Qt.alpha("white", 0.16)

                // Clicks on the dock itself don't close the menu.
                MouseArea { anchors.fill: parent }

                // A thin line of light along the top edge.
                Rectangle {
                    anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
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
                    spacing: Math.round(14 * consolePane.u)

                    C.RoundAction {
                        id: centerSettings
                        symbol: "gear"
                        text: qsTr("Settings")
                        shown: consolePane.centerOpen
                        order: Math.max(0, consolePane.centerItems.indexOf(centerSettings))
                        focused: consolePane.centerOpen && consolePane.centerItems[consolePane.centerIndex] === centerSettings
                        onClicked: { consolePane.centerOpen = false; root.showSettingsDialog(); }
                    }

                    C.RoundAction {
                        id: centerRest
                        symbol: "moon"
                        text: qsTr("Rest Mode")
                        visible: consolePane.current !== null && consolePane.current.canRest
                        shown: consolePane.centerOpen
                        order: Math.max(0, consolePane.centerItems.indexOf(centerRest))
                        focused: consolePane.centerOpen && consolePane.centerItems[consolePane.centerIndex] === centerRest
                        onClicked: { consolePane.centerOpen = false; if (consolePane.current) consolePane.current.restHost(); }
                    }

                    C.RoundAction {
                        id: centerQuit
                        symbol: "power"
                        text: qsTr("Quit Farplay")
                        shown: consolePane.centerOpen
                        order: Math.max(0, consolePane.centerItems.indexOf(centerQuit))
                        focused: consolePane.centerOpen && consolePane.centerItems[consolePane.centerIndex] === centerQuit
                        onClicked: Qt.quit()
                    }
                }
            }

            // Without a controller, say how to leave.
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Math.round(18 * consolePane.u)
                spacing: Math.round(8 * consolePane.u)
                visible: Chiaki.controllers.length === 0

                C.KeyHint { key: "Esc"; color: "white" }
                Label {
                    text: qsTr("Close")
                    color: Qt.alpha("white", 0.7)
                    font.pixelSize: Math.round(14 * consolePane.u)
                }
            }
        }
    }

    // For screenshots: CHIAKI_NG_LOOK=center shows the menu open.
    Timer { interval: 1500; running: lookView === "center"; onTriggered: consolePane.openCenter() }
}
