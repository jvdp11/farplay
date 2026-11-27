import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import "controls" as C

import org.streetpea.chiaking

Item {
    id: root
    property list<Item> restoreFocusItems
    property bool initialAsk: false
    // The help of the control under the pointer; dialogs show it in their help line.
    property string hoverHelp: ""
    // Everything is sized for a screen across the room and grows with the
    // window, so it reads the same on a desk monitor and on a television.
    // Corners are rounded like a console's own menus, whatever the desktop uses.
    readonly property int corner: Math.round(12 * ui)
    readonly property real ui: Math.max(1.0, Math.min(2.0, height / 900))
    readonly property int streamPanelWidth: Math.round(Math.min(width - 48 * ui, 1240 * ui))
    readonly property bool preferSeparateStreamSettingsWindows: Chiaki.window.runtimeRendererBackend === 1 && Chiaki.session
    property bool useSeparateStreamSettingsWindows: false
    // A panel the stream menu opened was closed with Back: the menu comes back.
    signal streamPanelClosed()
    property bool switchingStreamPanel: false
    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.primary: theme.surface
    Material.background: theme.background
    Material.foreground: theme.foreground

    function controllerButton(name) {
        let type = "deck";
        for (let i = 0; i < Chiaki.controllers.length; ++i) {
            if (Chiaki.controllers[i].playStation) {
                type = "ps";
                break;
            }
        }
        return "image://svg/button-%1#%2".arg(type).arg(name);
    }
    function grabInput(item) {
        Chiaki.window.grabInput();
        restoreFocusItems.push(Window.window.activeFocusItem);
        if (item)
            item.forceActiveFocus(Qt.TabFocusReason);
    }

    function releaseInput() {
        Chiaki.window.releaseInput();
        let item = restoreFocusItems.pop();
        if (item && item.visible)
            item.forceActiveFocus(Qt.TabFocusReason);
    }

    function autoRegister(auto, host, ps5) {
        if(auto)
            Chiaki.autoRegister()
        else
            showRegistDialog(host, ps5);
    }

    function openDisplaySettings() {
        useSeparateStreamSettingsWindows = preferSeparateStreamSettingsWindows;
        const loader = useSeparateStreamSettingsWindows ? separateDisplaySettingsLoader : displaySettingsLoader;
        if(loader.status == Loader.Ready)
        {
            if(placeboSettingsRect.opacity || displaySettingsRect.opacity || colorMappingSettingsRect.opacity) {
                switchingStreamPanel = true;
                closeDialog();
                switchingStreamPanel = false;
            }
            displaySettingsRect.opacity = 1.0;
            grabInput(loader);
            if (!loader.item.restoreFocusItem) {
                let item = loader.item.mainItem.nextItemInFocusChain();
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
            } else {
                loader.item.restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
                loader.item.restoreFocusItem = null;
            }
        }
    }
    function openPlaceboSettings() {
        if (!displaySettingsRect.opacity && !placeboSettingsRect.opacity && !colorMappingSettingsRect.opacity)
            useSeparateStreamSettingsWindows = preferSeparateStreamSettingsWindows;
        const loader = useSeparateStreamSettingsWindows ? separatePlaceboSettingsLoader : placeboSettingsLoader;
        if(loader.status == Loader.Ready)
        {
            if(placeboSettingsRect.opacity || displaySettingsRect.opacity || colorMappingSettingsRect.opacity) {
                switchingStreamPanel = true;
                closeDialog();
                switchingStreamPanel = false;
            }
            placeboSettingsRect.opacity = 1.0;
            grabInput(loader);
            if (!loader.item.restoreFocusItem) {
                let item = loader.item.mainItem.nextItemInFocusChain();
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
            } else {
                loader.item.restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
                loader.item.restoreFocusItem = null;
            }
        }
    }

    function closeDialog() {
       if(displaySettingsRect.opacity) {
        displaySettingsRect.opacity = 0.0;
        const loader = useSeparateStreamSettingsWindows ? separateDisplaySettingsLoader : displaySettingsLoader;
        loader.item.restoreFocusItem = Window.window.activeFocusItem;
        releaseInput();
        useSeparateStreamSettingsWindows = false;
        streamPanelClosed();
       }
       else if(placeboSettingsRect.opacity) {
        placeboSettingsRect.opacity = 0.0;
        const loader = useSeparateStreamSettingsWindows ? separatePlaceboSettingsLoader : placeboSettingsLoader;
        loader.item.restoreFocusItem = Window.window.activeFocusItem;
        releaseInput();
        useSeparateStreamSettingsWindows = false;
        streamPanelClosed();
       }
       else if(colorMappingSettingsRect.opacity) {
        releaseInput();
        colorMappingSettingsRect.opacity = 0.0;
        const loader = useSeparateStreamSettingsWindows ? separateColorMappingSettingsLoader : colorMappingSettingsLoader;
        loader.item.restoreFocusItem = Window.window.activeFocusItem;
        root.openPlaceboSettings();
       }
       else
        stack.pop();
    }

    function showMainView() {
        if(displaySettingsRect.opacity) {
            displaySettingsRect.opacity = 0.0;
            const loader = useSeparateStreamSettingsWindows ? separateDisplaySettingsLoader : displaySettingsLoader;
            loader.item.restoreFocusItem = Window.window.activeFocusItem;
            releaseInput();
            useSeparateStreamSettingsWindows = false;
        }
        else if(placeboSettingsRect.opacity) {
            placeboSettingsRect.opacity = 0.0;
            const loader = useSeparateStreamSettingsWindows ? separatePlaceboSettingsLoader : placeboSettingsLoader;
            loader.item.restoreFocusItem = Window.window.activeFocusItem;
            releaseInput();
            useSeparateStreamSettingsWindows = false;
        }
        else if(colorMappingSettingsRect.opacity) {
            colorMappingSettingsRect.opacity = 0.0;
            const loader = useSeparateStreamSettingsWindows ? separateColorMappingSettingsLoader : colorMappingSettingsLoader;
            loader.item.restoreFocusItem = Window.window.activeFocusItem;
            releaseInput();
            useSeparateStreamSettingsWindows = false;
        }
        if (stack.depth > 1)
            stack.pop(stack.get(0));
        else
            stack.replace(stack.get(0), mainViewComponent);
    }

    function showStreamView() {
        stack.replace(stack.get(0), streamViewComponent);
    }

    function showPsnView() {
        stack.replace(stack.get(0), psnViewComponent, {}, StackView.Immediate)
    }

    function showManualHostDialog() {
        stack.push(manualHostDialogComponent);
    }

    function showConfirmDialog(title, text, callback, rejectCallback = null) {
        confirmDialog.title = title;
        confirmDialog.text = text;
        confirmDialog.callback = callback;
        confirmDialog.rejectCallback = rejectCallback;
        confirmDialog.restoreFocusItem = Window.window.activeFocusItem;
        confirmDialog.open();
    }

    function showInfoDialog(title, text) {
        infoDialog.title = title;
        infoDialog.text = text;
        infoDialog.restoreFocusItem = Window.window.activeFocusItem;
        infoDialog.open();
    }

    function showRendererFallbackDialog(reason) {
        showInfoDialog(qsTr("Renderer Fallback"),
                       qsTr("Vulkan renderer is unavailable and Farplay switched to OpenGL.\n\nReason: %1").arg(reason));
    }

    function showRegistDialog(host, ps5) {
        stack.push(registDialogComponent, {host: host, ps5: ps5});
    }

    function showSettingsDialog() {
        stack.push(settingsDialogComponent);
    }

    function showDisplaySettingsDialog() {
        stack.push(displaySettingsDialogComponent);
    }

    function showPlaceboSettingsDialog() {
        stack.push(placeboSettingsDialogComponent);
    }

    function showPlaceboColorMappingDialog() {
        if(placeboSettingsRect.opacity)
        {
            root.closeDialog();
            useSeparateStreamSettingsWindows = preferSeparateStreamSettingsWindows;
            const loader = useSeparateStreamSettingsWindows ? separateColorMappingSettingsLoader : colorMappingSettingsLoader;
            if(loader.status == Loader.Ready)
            {
                grabInput(loader);
                colorMappingSettingsRect.opacity = 1.0;
                if (!loader.item.restoreFocusItem) {
                    let item = loader.item.mainItem.nextItemInFocusChain();
                    if (item)
                        item.forceActiveFocus(Qt.TabFocusReason);
                } else {
                    loader.item.restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
                    loader.item.restoreFocusItem = null;
                }
            }
        }
        else
            stack.push(placeboColorMappingDialogComponent);
    }

    function showProfileDialog() {
        stack.push(profileDialogComponent)
    }

    function showConsolePinDialog(consoleIndex) {
        stack.push(consolePinDialogComponent, {consoleIndex: consoleIndex});
    }

    function showWelcome() {
        stack.push(welcomeViewComponent);
    }

    // A soft tick and a pulse on the controller: 0 moving, 1 choosing, 2 going back.
    function tick(kind) {
        Chiaki.navigationTick(kind);
    }

    function showPSNTokenDialog(psnurl, expired) {
        stack.push(psnTokenDialogComponent, {psnurl: psnurl, expired: expired});
    }

    function showControllerMappingDialog() {
        stack.push(controllerMappingDialogComponent)
    }

    Component.onCompleted: {
        Chiaki.settings.refreshPsnOnlineId();
        if (Chiaki.session)
            stack.replace(stack.get(0), streamViewComponent, {}, StackView.Immediate);
        else if (Chiaki.autoConnect)
            stack.replace(stack.get(0), autoConnectViewComponent, {}, StackView.Immediate);
    }

    AmbientBackground {
        anchors.fill: parent
        visible: !Chiaki.window.hasVideo && !Chiaki.window.keepVideo
    }

    StackView {
        id: stack
        anchors.fill: parent
        hoverEnabled: false
        initialItem: mainViewComponent
        font.pixelSize: Math.round(17 * root.ui)

        // Pages slide a little and fade, in and out the same way.
        pushEnter: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { property: "x"; from: 48 * root.ui; to: 0; duration: 220; easing.type: Easing.OutCubic }
            }
        }
        pushExit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 160; easing.type: Easing.OutCubic }
        }
        popEnter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
        }
        popExit: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 160; easing.type: Easing.OutCubic }
                NumberAnimation { property: "x"; from: 0; to: 48 * root.ui; duration: 160; easing.type: Easing.OutCubic }
            }
        }

        replaceEnter: Transition {
            PropertyAnimation {
                property: "opacity"
                from: 0.01
                to: 1.0
                duration: 200
            }
        }

        replaceExit: Transition {
            PropertyAnimation {
                property: "opacity"
                from: 1.0
                to: 0.0
                duration: 200
            }
        }
    }

    // For screenshots: CHIAKI_NG_LOOK=stream:display, stream:placebo and
    // stream:colormapping open these panels the way the stream menu does.
    // stream:display:numeric sets the peak and the contrast to numbers first, so
    // their sliders show, and stream:display:auto puts both back.
    Timer {
        interval: 1500
        running: lookView.startsWith("stream:")
        onTriggered: {
            if (lookView.startsWith("stream:display")) {
                if (lookView.endsWith(":numeric") || lookView.endsWith(":auto")) {
                    Chiaki.settings.displayTargetPeak = lookView.endsWith(":numeric") ? 1000 : 0;
                    Chiaki.settings.displayTargetContrast = lookView.endsWith(":numeric") ? 1000 : 0;
                }
                root.openDisplaySettings();
            } else {
                root.openPlaceboSettings();
                if (lookView.startsWith("stream:colormapping"))
                    root.showPlaceboColorMappingDialog();
            }
        }
    }

    // The panels the stream menu opens over the picture. They are sized with
    // the rest of the interface, so what is in them always fits, and are
    // nearly opaque, so the game doesn't show through the text.
    // The picture sinks into the dark behind a panel, as it does behind the stream menu.
    Rectangle {
        anchors.fill: parent
        visible: opacity > 0
        opacity: !root.useSeparateStreamSettingsWindows
                 && (placeboSettingsRect.opacity || displaySettingsRect.opacity || colorMappingSettingsRect.opacity) ? 1.0 : 0.0
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.alpha("#05050a", 0.35) }
            GradientStop { position: 0.6; color: Qt.alpha("#05050a", 0.70) }
            GradientStop { position: 1.0; color: Qt.alpha("#05050a", 0.92) }
        }

        Behavior on opacity { NumberAnimation { duration: 180 } }

        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: parent.height * 0.4
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.alpha(theme.accent, 0.20) }
            }
        }
    }

    component StreamPanel: Rectangle {
        // The height its contents ask for; the window caps it.
        property real wantedHeight: Math.round(680 * root.ui)
        opacity: 0.0
        visible: opacity && !root.useSeparateStreamSettingsWindows
        // It rises from where the stream menu's dock stood and wears the same dark glass as
        // the menu's cards, whatever the theme, so it reads as one more card of that menu.
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: Math.round((opacity > 0 ? 56 : 24) * root.ui)
        }
        width: root.streamPanelWidth
        height: Math.round(Math.min(root.height - 96 * root.ui, wantedHeight))
        radius: Math.round(root.corner * 1.6)
        color: Qt.alpha("#16161e", 0.96)
        border.width: 1
        border.color: Qt.alpha("white", 0.18)
        Material.theme: Material.Dark
        Material.foreground: "white"
        Material.background: "#16161e"

        Behavior on anchors.bottomMargin { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        // A thin line of light along the top edge, as on the dock.
        Rectangle {
            anchors { top: parent.top; horizontalCenter: parent.horizontalCenter }
            width: parent.width - parent.radius * 2
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha("white", 0.5) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    StreamPanel {
        id: placeboSettingsRect
        Loader {
            anchors.fill: parent
            id: placeboSettingsLoader
            sourceComponent: placeboSettingsDialogComponent
        }
    }
    StreamPanel {
        id: displaySettingsRect
        // The header, the rows there are and the help line under them.
        wantedHeight: Math.round((displaySettingsLoader.item ? displaySettingsLoader.item.gridHeight : 0) + 172 * root.ui)
        Loader {
            anchors.fill: parent
            id: displaySettingsLoader
            sourceComponent: displaySettingsDialogComponent
        }
    }
    StreamPanel {
        id: colorMappingSettingsRect
        Loader {
            anchors.fill: parent
            id: colorMappingSettingsLoader
            sourceComponent: placeboColorMappingDialogComponent
        }
    }

    Window {
        id: separateDisplaySettingsWindow
        visible: useSeparateStreamSettingsWindows && displaySettingsRect.opacity > 0.0
        transientParent: Chiaki.window
        flags: Qt.Dialog | Qt.FramelessWindowHint
        color: Material.background
        modality: Qt.NonModal
        // The same place and size as the panel it stands in for.
        x: Math.round(root.mapToGlobal(0, 0).x + (root.width - width) / 2)
        y: Math.round(root.mapToGlobal(0, 0).y + (root.height - height) / 2)
        width: root.streamPanelWidth
        height: Math.round(Math.min(root.height - 48 * root.ui, (separateDisplaySettingsLoader.item ? separateDisplaySettingsLoader.item.gridHeight : 0) + 172 * root.ui))
        onVisibleChanged: if (visible) requestActivate()

        Shortcut {
            sequence: "Ctrl+O"
            onActivated: root.closeDialog()
        }

        Shortcut {
            sequence: StandardKey.Cancel
            onActivated: root.closeDialog()
        }

        Loader {
            anchors.fill: parent
            id: separateDisplaySettingsLoader
            sourceComponent: displaySettingsDialogComponent
        }
    }

    Window {
        id: separatePlaceboSettingsWindow
        visible: useSeparateStreamSettingsWindows && placeboSettingsRect.opacity > 0.0
        transientParent: Chiaki.window
        flags: Qt.Dialog | Qt.FramelessWindowHint
        color: Material.background
        modality: Qt.NonModal
        x: Math.round(root.mapToGlobal(0, 0).x + (root.width - width) / 2)
        y: Math.round(root.mapToGlobal(0, 0).y + (root.height - height) / 2)
        width: root.streamPanelWidth
        height: placeboSettingsRect.height
        onVisibleChanged: if (visible) requestActivate()

        Shortcut {
            sequence: "Ctrl+O"
            onActivated: root.closeDialog()
        }

        Shortcut {
            sequence: StandardKey.Cancel
            onActivated: root.closeDialog()
        }

        Loader {
            anchors.fill: parent
            id: separatePlaceboSettingsLoader
            sourceComponent: placeboSettingsDialogComponent
        }
    }

    Window {
        id: separateColorMappingSettingsWindow
        visible: useSeparateStreamSettingsWindows && colorMappingSettingsRect.opacity > 0.0
        transientParent: Chiaki.window
        flags: Qt.Dialog | Qt.FramelessWindowHint
        color: Material.background
        modality: Qt.NonModal
        x: Math.round(root.mapToGlobal(0, 0).x + (root.width - width) / 2)
        y: Math.round(root.mapToGlobal(0, 0).y + (root.height - height) / 2)
        width: root.streamPanelWidth
        height: colorMappingSettingsRect.height
        onVisibleChanged: if (visible) requestActivate()

        Shortcut {
            sequence: "Ctrl+O"
            onActivated: root.closeDialog()
        }

        Shortcut {
            sequence: StandardKey.Cancel
            onActivated: root.closeDialog()
        }

        Loader {
            anchors.fill: parent
            id: separateColorMappingSettingsLoader
            sourceComponent: placeboColorMappingDialogComponent
        }
    }
    // Trouble, said briefly: a panel that rises from the bottom and leaves again.
    Rectangle {
        id: errorToast
        readonly property bool shown: errorHideTimer.running
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: Math.round(40 * root.ui)
        }
        color: theme.surface
        border.color: Qt.alpha(theme.colors.red, 0.7)
        width: errorLayout.width + Math.round(64 * root.ui)
        height: errorLayout.height + Math.round(32 * root.ui)
        radius: Math.round(root.corner * 1.5)
        opacity: shown ? 1.0 : 0.0
        visible: opacity > 0
        transform: Translate {
            y: errorToast.shown ? 0 : Math.round(24 * root.ui)

            Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        }

        Behavior on opacity { NumberAnimation { duration: 260 } }

        ColumnLayout {
            id: errorLayout
            anchors.centerIn: parent
            spacing: Math.round(4 * root.ui)

            Label {
                id: errorTitleLabel
                Layout.alignment: Qt.AlignCenter
                color: theme.colors.red
                font.bold: true
                font.pixelSize: Math.round(22 * root.ui)
            }

            Label {
                id: errorTextLabel
                Layout.alignment: Qt.AlignCenter
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Math.round(18 * root.ui)
            }
        }

        Timer {
            id: errorHideTimer
            interval: 2000
        }
    }

    Dialog {
        id: infoDialog
        property alias text: infoDialogLabel.text
        property Item restoreFocusItem
        parent: Overlay.overlay
        // Popups hang off the overlay, outside the themed root, so they carry the palette themselves.
        Material.theme: theme.light ? Material.Light : Material.Dark
        Material.accent: theme.accent
        Material.background: theme.surface
        Material.foreground: theme.foreground
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        modal: true
        padding: Math.round(30 * root.ui)
        font.pixelSize: Math.round(17 * root.ui)
        background: Rectangle {
            color: theme.surface
            border.color: theme.border
            radius: Math.round(root.corner * 1.5)
        }
        Overlay.modal: Item {
            // The overlay has no size of its own here, so the dim takes the root's.
            Rectangle {
                width: root.width
                height: root.height
                color: Qt.alpha("black", theme.light ? 0.3 : 0.5)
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
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120 }
                NumberAnimation { property: "scale"; from: 1.0; to: 0.97; duration: 120 }
            }
        }
        onOpened: infoDialogLabel.forceActiveFocus(Qt.TabFocusReason)
        onClosed: {
            if (restoreFocusItem)
                restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
            infoDialogLabel.focus = false;
        }

        Component.onCompleted: {
            header.horizontalAlignment = Text.AlignHCenter;
            header.font.bold = true;
            header.font.pixelSize = Math.round(22 * root.ui);
            header.background = null;
        }

        ColumnLayout {
            spacing: 20

            Label {
                id: infoDialogLabel
                Keys.onEscapePressed: infoDialog.close()
                Keys.onReturnPressed: infoDialog.close()
            }

            RowLayout {
                Layout.alignment: Qt.AlignCenter

                C.ActionButton {
                    text: qsTr("OK")
                    onClicked: infoDialog.close()
                    glyph: "cross"
                    key: "Enter"
                    primary: true
                }
            }
        }
    }

    ConfirmDialog {
        id: confirmDialog
    }

    // Who is signed in to PSN, asked for whenever the token is new.
    Connections {
        target: Chiaki.settings
        function onPsnAuthTokenChanged() { Chiaki.settings.refreshPsnOnlineId(); }
    }

    Connections {
        target: Chiaki

        function onSessionChanged() {
            if (Chiaki.session)
                root.showStreamView();
        }

        function onShowPsnView() {
            root.showPsnView();
        }

        function onPsnCredsExpired() {
            Chiaki.settings.psnRefreshToken = ""
            Chiaki.settings.psnAuthToken = ""
            Chiaki.settings.psnAuthTokenExpiry = ""
            Chiaki.settings.psnAccountId = ""
            root.showPSNTokenDialog(true);
        }

        function onError(title, text) {
            errorTitleLabel.text = title;
            errorTextLabel.text = text;
            errorHideTimer.start();
        }

        function onRegistDialogRequested(host, ps5, duid) {
            if(!duid)
                showRegistDialog(host, ps5);
            else
            {
                if(ps5)
                    root.showConfirmDialog(qsTr("Register Console"), qsTr("Register this console automatically through your PSN account?\nChoose No to enter the 8-digit link code yourself."), () => root.autoRegister(true, host, ps5), () => root.autoRegister(false, host, ps5))
                else
                    root.showConfirmDialog(qsTr("Register Console"), qsTr("Register this console automatically through your PSN account?\nThis works only for the PS4 set as your primary console. Choose No to enter the 8-digit link code yourself."), () => root.autoRegister(true, host, ps5), () => root.autoRegister(false, host, ps5))
            }
        }

        function onWakeupStartInitiated() {
            stack.replace(stack.get(0), autoConnectViewComponent, {}, StackView.Immediate);
        }
    }

    Component {
        id: mainViewComponent
        MainView { }
    }

    Component {
        id: streamViewComponent
        StreamView { }
    }

    Component {
        id: autoConnectViewComponent
        AutoConnectView { }
    }

    Component {
        id: psnViewComponent
        PsnView {}
    }

    Component {
        id: manualHostDialogComponent
        ManualHostDialog { }
    }

    Component {
        id: settingsDialogComponent
        SettingsDialog { }
    }

    Component {
        id: displaySettingsDialogComponent
        DisplaySettingsDialog { }
    }

    Component {
        id: placeboSettingsDialogComponent
        PlaceboSettingsDialog { }
    }

    Component {
        id: placeboColorMappingDialogComponent
        PlaceboColorMappingDialog { }
    }

    Component {
        id: profileDialogComponent
        ProfileDialog { }
    }

    Component {
        id: consolePinDialogComponent
        ConsolePinDialog { }
    }

    Component {
        id: welcomeViewComponent
        WelcomeView { }
    }

    Component {
        id: psnTokenDialogComponent
        PSNTokenDialog { }
    }

    Component {
        id: registDialogComponent
        RegistDialog { }
    }

    Component {
        id: controllerMappingDialogComponent
        ControllerMappingDialog { }
    }
}
